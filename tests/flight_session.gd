extends SceneTree

## Hold the network queue while the real menu, hangar and flight HUD exchange control.
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func settle() -> void:
	for i in 4:
		await process_frame


func _run() -> void:
	ScreenKit.pinned = "touch"
	var online = root.get_node("Online")
	var game = root.get_node("Game")
	online.busy = true
	online.token = ""
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var menu = main.menu
	menu._show_login()
	menu._begin_create()
	menu.email_edit.text = "test@example.test"
	menu.password_edit.text = "short"
	menu._submit_register()
	check(online._queue.is_empty(), "Short passwords must stay local")
	menu.password_edit.text = "test password"
	menu.confirm_edit.text = menu.password_edit.text
	menu.reveal.button_pressed = true
	check(not menu.confirm_edit.secret and not menu.password_edit.secret, "Show both fields together")
	menu._submit_register()
	menu._submit_register()
	check(online._queue.size() == 1 and menu.password_edit.secret and menu.create_button.disabled, "One masked submission")
	menu._on_online("/api/register", false, {"error":"Try again"})
	check(menu.password_edit.editable and not menu.create_button.disabled, "Unlock after failed request")
	online._queue.clear()
	online.token = "test-session"
	var a := "flight-test-%d" % Time.get_ticks_usec()
	var b := a + "-b"
	online.world_id = "world-1"
	online.mothership_id = a
	menu.chosen_ship = a
	game.begin_new("kestrel")
	game.mode = "berth"
	game.sim.player.scrip = 517
	var path: String = game.save_path()
	var log_data: Dictionary = game.snapshot()
	var broken := log_data.duplicate(true)
	broken.player.erase("hp")
	check(game.load_online(broken, "kestrel") != "" and game.sim.player.scrip == 517, "Keep the current flight on invalid load")
	main._open_hangar()
	for size in [Vector2i(390, 844), Vector2i(844, 390), Vector2i(1280, 720)]:
		root.size = size
		await settle()
		var roster: Rect2 = main.hangar.get_node("hangar/roster").get_global_rect()
		var launch: Rect2 = main.hangar.launch_button.get_global_rect()
		check(root.get_visible_rect().encloses(roster) and root.get_visible_rect().encloses(launch), "Hangar in bounds at %s" % size)
		check(not roster.intersects(launch), "Launch stays clear of the roster")
	game.cloud_save()
	main._on_hangar_back()
	check(not online.in_world() and online.mothership_id.is_empty(), "Back ends the old flight")
	check(online._queue.size() == 3 and online._queue[0].path == "/api/motherships/%s/save" % a and online._queue[1].path.ends_with("/leave"), "Final log precedes leave and roster refresh")
	menu._pick_ship(b)
	var count: int = online._queue.size()
	game._process(20.)
	check(online._queue.size() == count and not online.in_world(), "Preview cannot autosave over another ship")
	menu._fill_worlds(true, {"worlds":[{"id":"world-1", "status":"available"}]})
	menu._enter_listed("world-1")
	menu._enter_listed("world-1")
	check(online._queue.size() == count + 1 and menu.world_back.disabled, "Only one join at a time")
	menu._on_online("/api/worlds/world-1/enter", false, {"error":"Try again"})
	check(not menu.world_back.disabled and not menu.refresh_worlds.disabled, "Allow retry after a failed join")
	game.helm.fire = true
	game.orders["boost"] = true
	online.world_id = "world-1"
	online.mothership_id = b
	main._on_enter_world({"mothership":{"class_id":"anvil"}, "save":null})
	check(game.save_path() != path and game.has_save(), "Independent checkpoints")
	check(not game.helm.fire and game.orders.is_empty(), "Clear stale commands on launch")
	var hud = main.hud
	hud._toggle_pause()
	root.size = Vector2i(390, 844)
	await settle()
	check(hud.modal_shade.visible and not hud.load_log.disabled and root.get_visible_rect().encloses(hud.pause_box.get_global_rect()), "Pause fits and only offers valid actions")
	hud._toggle_pause()
	check(not hud.modal_shade.visible, "Resume restores helm input")
	var first_flight: String = game.save_path()
	count = online._queue.size()
	game.sim.player.alive = false
	game.cloud_save()
	game.write_save()
	check(online._queue.size() == count and game.try_load() == "" and game.sim.player.alive, "A destroyed ship never replaces a playable checkpoint")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(first_flight))
	online.mothership_id = a
	check(game.load_online(log_data, "kestrel") == "", "Restore a complete flight")
	game.sim.player.scrip = 1
	check(game.try_load() == "" and game.sim.player.scrip == 517, "Recover the matching checkpoint")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not failures:
		print("FLIGHT SESSION PASS")
	quit(failures)
