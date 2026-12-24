extends SceneTree

## The command strip, order keys and the gauntlet, driven through real input.
var game
var main
var fails := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		push_error("FAIL " + what)


func settle(frames := 3) -> void:
	for i in frames:
		await process_frame


func key(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	await settle()


func tap_key(code: Key) -> void:
	await key(code)
	await key(code, false)


func press(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = root.get_screen_transform() * at
	event.global_position = event.position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	Input.parse_input_event(event)
	await settle()


func chip(kind: String, value := "") -> Vector2:
	for row in main.hud.strip.chips:
		if row.kind == kind and row.value == value:
			return row.rect.get_center() * main.hud.strip.unit
	check(false, "no chip %s %s" % [kind, value])
	return Vector2.ZERO


func click(kind: String, value := "") -> void:
	var at := chip(kind, value)
	await press(at, true)
	await press(at, false)


func _run() -> void:
	ScreenKit.pinned = "desk"
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	game = root.get_node("Game")
	await settle(4)
	await _gauntlet()
	await _helm()
	await _hangar()
	ScreenKit.pinned = "touch"
	await _touch()
	ScreenKit.pinned = ""
	if fails == 0:
		print("PASS command_view")
	quit(fails)


func _gauntlet() -> void:
	main.menu.start_gauntlet.emit("kestrel")
	await settle(4)
	var sim = game.sim
	var hud = main.hud
	check(game.combat and not sim.gauntlet.is_empty(), "the title opens a gauntlet")
	check(sim.player.class_id == "kestrel" and hud.strip.visible, "the wing strip is up")
	check(hud.strip.rows() == 5, "five boats on the strip")
	for size in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(2560, 1080), Vector2i(1000, 720)]:
		root.size = size
		await settle(4)
		_clear_of_keys(size)
	root.size = Vector2i(1280, 720)
	await settle(4)
	sim.player.max_hp = 9000.0
	sim.player.hp = 9000.0
	sim.gauntlet.clock = 0.02
	await settle(6)
	check(Gauntlet.left(sim) == 2, "the first wave arrives")
	await tap_key(KEY_T)
	check(sim.wing.order == "attack", "T sends the wing in")
	await click("wing", "hold")
	check(sim.wing.order == "hold", "the Hold chip holds")
	await tap_key(KEY_Y)
	check(sim.wing.order == "escort", "Y brings it back to the keel")
	await tap_key(KEY_7)
	check(sim.helm.power == "guns", "7 feeds the guns")
	await click("power", "screens")
	check(sim.helm.power == "screens", "the bus chips work")
	await tap_key(KEY_5)
	check(main.sector.director.weapon == "seeker", "5 selects seekers")
	await tap_key(KEY_6)
	check(main.sector.director.weapon == "flak", "6 selects flak")
	await tap_key(KEY_V)
	check(sim.helm.track, "V tracks")
	await key(KEY_X)
	check(sim.helm.braking, "X brakes while held")
	await key(KEY_X, false)
	check(not sim.helm.braking, "and lets go")
	var at := chip("brake")
	await press(at, true)
	check(sim.helm.braking, "the Brake chip brakes while held")
	await press(at + Vector2(300, -200), false)
	check(not sim.helm.braking, "and lets go wherever the button lifts")
	var boat: Dictionary = sim.craft[0]
	await click("boat", str(boat.uid))
	check(boat.state in ["returning", "docked"], "a boat's row recalls it")
	sim.gauntlet.state = "won"
	await create_timer(1.6).timeout
	check(game.fight_over() and hud.results.visible, "a won gauntlet shows its score")
	check("kills" in hud.duel_note.text and not hud.strip.visible, "with the kills, and the strip away")
	main.restart_fight()
	await settle(4)
	check(game.sim != sim and game.sim.gauntlet.wave == 0 and not hud.results.visible, "a rematch starts clean")


func _clear_of_keys(size: Vector2i) -> void:
	var hud = main.hud
	var view: Rect2 = Rect2(Vector2.ZERO, root.get_visible_rect().size)
	var busy: Array = []
	for slot in hud.battle.slots.values():
		busy.append(Rect2(slot.position * hud.battle.unit, slot.size * hud.battle.unit))
	busy.append(Rect2((hud.battle.radar - Vector2(58, 57)) * hud.battle.unit, Vector2(230, 115) * hud.battle.unit))
	for row in hud.strip.chips:
		var rect := Rect2(row.rect.position * hud.strip.unit, row.rect.size * hud.strip.unit)
		check(view.encloses(rect), "%s %s on screen at %s" % [row.kind, row.value, size])
		for other in busy:
			check(not rect.grow(-0.5).intersects(other), "%s %s clear of the keys at %s" % [row.kind, row.value, size])


func _helm() -> void:
	game.begin_new("kestrel")
	main._enter_sector()
	await settle(4)
	var sim = game.sim
	var hud = main.hud
	await tap_key(KEY_I)
	check(hud.panel_kind == "dossier", "I opens the dossier")
	await tap_key(KEY_I)
	var heading := float(sim.player.rot)
	await key(KEY_D)
	await settle(6)
	await key(KEY_D, false)
	check(hud.panel_kind != "dossier" and not is_equal_approx(sim.player.rot, heading), "D only turns")
	await tap_key(KEY_Z)
	check(sim.helm.cruise or float(sim.helm.spool) > 0.0, "Z spools the cruise drive")
	await tap_key(KEY_X)
	check(not sim.helm.cruise and float(sim.helm.spool) <= 0.0, "the brake drops it")
	await click("wing", "scramble")
	await settle(4)
	check(not Wing.flying(sim).is_empty(), "Scramble puts the fighter out")
	await tap_key(KEY_H)
	check(hud.panel_kind == "hangar" and hud.hangar_rows.size() == sim.craft.size(), "the hangar lists every boat")
	await tap_key(KEY_R)
	check(sim.wing.order == "recall", "R recalls the wing")
	for row in hud.strip.chips:
		var rect := Rect2(row.rect.position * hud.strip.unit, row.rect.size * hud.strip.unit)
		check(not rect.intersects(hud.panel.get_rect()) and not rect.intersects(hud.cluster.get_rect()), "%s %s clear of the sheet" % [row.kind, row.value])


func _tap_control(button: Control) -> void:
	var point := button.get_global_rect().get_center()
	await press(point, true)
	await press(point, false)


func _hangar() -> void:
	var hud = main.hud
	var bay = hud.fleet_bay
	var sim = game.sim
	await tap_key(KEY_H)
	await _tap_control(hud.helm_readout)
	check(hud.panel_kind == "flight" and hud.helm_cargo.is_visible_in_tree(), "flight badge opens the full log")
	await tap_key(KEY_ESCAPE)
	var spare: Dictionary = sim._make_craft("fighter",2)
	sim.craft.append(spare)
	var lost: Dictionary = sim._make_craft("picket",1)
	lost.state = "lost"
	sim.craft.append(lost)
	await tap_key(KEY_H)
	await _tap_control(bay.next)
	check(bay.page == 1 and bay.actions[0].get_meta("uid") == spare.uid, "second page selects the right hull")
	await _tap_control(bay.actions[0])
	check(spare.state != "docked" and bay.actions[0].text == "Recall", "launch by UID on the second page")
	await _tap_control(bay.actions[0])
	check(spare.state in ["returning","docked"], "recall by UID")
	check(bay.actions[1].text == "Rebuild", "a lost picket can be rebuilt")
	await _tap_control(bay.actions[1])
	check(hud.foundry.visible and hud.foundry.recipe.id == "picket" and not sim.works.active, "rebuild previews the plan without spending")
	await tap_key(KEY_H)
	ScreenKit.pinned = "touch"
	for size in [Vector2i(412,915), Vector2i(844,390), Vector2i(360,800)]:
		root.size = size
		await settle(4)
		check(root.get_visible_rect().encloses(hud.panel.get_global_rect()), "hangar fits at %s" % size)
		check(bay.per_page == (5 if size.y > size.x else 3), "page length at %s" % size)
		for button in bay.get_children():
			if button.visible:
				check(hud.panel.get_global_rect().encloses(button.get_global_rect()), "button fits at %s" % size)
	var full_height: float = hud.panel.size.y
	sim.craft.pop_back()
	sim.craft.pop_back()
	await settle(4)
	check(hud.panel.size.y < full_height and not bay.actions[3].visible, "portrait hangar shrinks for a starter fleet")
	check(bay.build.position.y - bay.actions[2].position.y < bay.spacing, "no empty rows above the footer")
	sim.craft.append(spare)
	sim.craft.append(lost)
	await settle(4)
	check(hud.panel.size.y == full_height and bay.actions[4].visible, "delivery grows the open hangar")
	await _tap_control(bay.actions[4])
	check(hud.foundry.visible and hud.foundry.recipe.id == "picket", "touch layout opens the fifth ship's plan")
	await tap_key(KEY_ESCAPE)
	root.size = Vector2i(1280,720)
	await settle(4)


func _touch() -> void:
	main.start_gauntlet("vesper")
	await settle(4)
	var strip = main.hud.strip
	for row in strip.chips:
		check(row.kind != "boat", "a phone shows orders, not the roster")
	check(strip.chips.size() == 8, "five orders, brake, track and the bus (%d)" % strip.chips.size())
	await click("power", "next")
	check(game.sim.helm.power != "balanced", "the bus key steps through the presets")
