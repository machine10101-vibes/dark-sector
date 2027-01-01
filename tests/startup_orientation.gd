extends SceneTree

# Run with Godot --headless --script tests/startup_orientation.gd.
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	check(ProjectSettings.get_setting("display/window/handheld/orientation") == DisplayServer.SCREEN_SENSOR,
		"Startup must honor the user's rotation settings")
	ScreenKit.pinned = "touch"
	for start in [Vector2i(390, 844), Vector2i(844, 390)]:
		root.size = start
		var scene = load("res://scenes/main.tscn").instantiate()
		root.add_child(scene)
		var menu = scene.menu
		# Validate synchronously, before deferred layout can hide a landscape flash.
		check(menu.stage_host.size == root.get_visible_rect().size, "Wrong initial title size")
		check((menu.stage_view.size.y > menu.stage_view.size.x) == (start.y > start.x),
			"Wrong initial 3D viewport orientation")
		for i in 4:
			await process_frame
		check(root.get_visible_rect().encloses(menu.mast.get_global_rect()), "Title cropped")
		menu._show_login()
		menu.email_edit.text = "rotation@example.invalid"
		for next in [Vector2i(start.y, start.x), start]:
			root.size = next
			for i in 4:
				await process_frame
			check(menu.stage_host.size == root.get_visible_rect().size, "Stale title size")
			check(menu.dock.tall == (next.y > next.x), "Login did not adapt")
			check(menu.login_plate.is_visible_in_tree() and menu.email_edit.text == "rotation@example.invalid",
				"Login reset on rotation")
			check(root.get_visible_rect().encloses(menu.sign_in_button.get_global_rect()), "Sign-in button clipped")
		scene.queue_free()
		await process_frame
	print("Startup orientation failures: ", failures)
	quit(1 if failures else 0)
