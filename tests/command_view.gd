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
	await _records()
	await _spindle()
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
	check(not sim.helm.cruise, "the brake drops cruise immediately")
	# Spool decays over 0.7 simulation seconds, independent of rendering speed.
	if float(sim.helm.spool) > 0.:
		await create_timer(.75).timeout
	check(float(sim.helm.spool) <= 0., "the cruise drive has wound down")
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


func _records() -> void:
	game.begin_new("kestrel")
	main._enter_sector()
	await settle(4)
	var sim = game.sim
	var hud = main.hud
	var book = hud.ship_log
	var old_scale := Engine.time_scale
	Engine.time_scale = 0.
	sim.hold_npc = true
	sim.player.pos = sim.pocket_pos
	sim.focus = {"kind":"planet", "id":"mire", "pos":sim.planet("mire").pos}
	hud._open("dossier")
	await settle()
	check(book.planet.id == "mire" and book.known == 0 and not book.seam.contains("peat"), "focused planet, no resource spoilers")
	await _tap_control(book.next)
	check(book.planet.id == "vellum", "next survey")
	check(hud.menu_wheel(hud.panel.get_global_rect().get_center(), true) and book.planet.id == "mire", "wheel changes world without zoom")
	var probe = CraftOrders._first_docked(sim, "survey_probe")
	await _tap_control(book.action)
	check(probe.target == "mire" and probe.state != "docked", "dispatch probe to selected world")
	check(book.action.disabled and book.action.text == "Probe en route", "show active probe and prevent duplicate orders")
	for key in CraftOrders.LAYERS:
		sim.reveal_layer("mire", key)
	book.refresh()
	check(book.known == 7 and book.seam.contains("peat") and book.action.disabled, "complete survey reports seam and requires drone")
	var drone: Dictionary = sim._make_craft("harvest_drone", 1)
	sim.craft.append(drone)
	sim.player.pos = sim.planet("mire").pos + Vector2(CraftOrders.one_way_range(drone)+50, 0)
	book.refresh()
	check(book.action.disabled, "harvester out of range")
	sim.player.pos = sim.planet("mire").pos + Vector2(350, 0)
	book.refresh()
	await _tap_control(book.action)
	check(drone.target == "mire" and drone.state != "docked", "harvest correct seam")
	sim.player.pos = sim.pocket_pos
	hud._open("quest")
	await settle()
	var old_id: String = book.entry.id
	await _tap_control(book.next)
	check(book.entry.id != old_id, "charter navigation")
	await _tap_control(book.action)
	check(sim.contract.get("state") == "open" and book.leave.visible, "accept contract")
	if sim.contract.get("state") == "open":
		var pay := int(sim.contract.pay)
		var purse := int(sim.player.scrip)
		if sim.contract.kind == "haul_ore":
			sim.player.cargo[sim.contract.material] = sim.contract.need
		else:
			sim.contract.progress = sim.contract.need
		book.refresh()
		await _tap_control(book.action)
		check(sim.contract.is_empty() and sim.player.scrip == purse + pay, "collect once")
	sim.player.scrip = 21
	sim.heat.vellum_compact = 6.2
	sim.heat.red_keel = 31.
	sim.memory.vellum_compact = ["refused_hail"]
	hud._open("heat")
	await settle()
	check(book.pardons[0].text.contains("21") and book.pardons[1].disabled, "rounded costs and insufficient scrip")
	await _tap_control(book.pardons[0])
	check(sim.player.scrip == 0 and sim.heat.vellum_compact == 0 and sim.memory.vellum_compact.has("refused_hail"), "pardon keeps faction memory")
	for viewport in [Vector2i(360, 740), Vector2i(844, 390), Vector2i(412, 915), Vector2i(1280, 720)]:
		ScreenKit.pinned = "touch" if viewport.x < 900 else "desk"
		root.size = viewport
		await settle(3)
		for page in book.PAGES:
			hud._open(page)
			await settle(3)
			var frame: Rect2 = hud.panel.get_global_rect()
			check(root.get_visible_rect().encloses(frame), "%s panel fits at %s" % [page, viewport])
			for control in book.get_children():
				if control.visible:
					check(frame.encloses(control.get_global_rect()), "%s button fits at %s" % [page, viewport])
	await _tap_control(book.close)
	check(not hud.panel.visible, "close returns to flight")
	Engine.time_scale = old_scale


func _spindle() -> void:
	game.begin_new("kestrel")
	main._enter_sector()
	await settle(4)
	var hud = main.hud
	var sim = game.sim
	var deck = hud.spindle
	var old_scale := Engine.time_scale
	Engine.time_scale = 0.
	sim.player.pos = sim.city_pos + Vector2(310, 0)
	sim.player.scrip = 100
	sim.player.cargo = {"iron": 1, "copper": 2}
	await settle()
	check(hud.industry.mode == "city", "dock shortcut")
	await _tap_control(hud.industry)
	check(deck.visible and deck.quote == 24, "open live iron quote")
	await _tap_control(deck.action)
	check(sim.player.scrip == 76 and sim.player.cargo.iron == 2, "buy one iron")
	await _tap_control(deck.slots[1])
	check(deck.action.disabled and deck.quote == 126, "cannot overspend")
	await _tap_control(deck.tabs[2])
	await _tap_control(deck.slots[4])
	check(deck.action.disabled and deck.selected == "platinum", "short on gold")
	await _tap_control(deck.slots[2])
	await _tap_control(deck.action)
	check(sim.works.active and sim.works.id == "steel" and sim.player.cargo.copper == 1, "forge one batch")
	check(deck.action.disabled, "forge busy")
	await _tap_control(deck.close)
	await settle()
	await _tap_control(hud.industry)
	check(hud.panel_kind == "city" and deck.selected == "steel", "active forge reopens on its recipe")
	PlasmaHarvest._step_works(sim, 7.)
	check(sim.player.cargo.get("steel") == 1, "forge delivered steel")
	sim.player.cargo = {"iron": 3, "aluminum": 1, "copper": 2, "gold": 1, "scrap": 1, "titanium": 1, "steel": 1}
	await _tap_control(deck.tabs[1])
	check(deck.items.size() == 7 and deck.next.visible and deck.quote == 24, "whole-stack sell price")
	await _tap_control(deck.next)
	check(deck.page == 1 and deck.slots[0].visible and not deck.slots[1].visible, "seventh stack listed")
	check(hud.menu_wheel(hud.panel.get_global_rect().get_center(), true) and deck.page == 0, "page up on wheel")
	await _tap_control(deck.action)
	check(sim.player.scrip == 100 and not sim.player.cargo.has("iron") and not deck.action.visible, "sale cannot cascade to next stack")
	await _tap_control(deck.tabs[0])
	check(deck.quote == 15, "iron reprices after sale")
	sim.player.cargo = {"iron": deck.capacity}
	deck.refresh()
	check(deck.action.disabled, "no purchase into a full hold")
	sim.player.cargo = {"iron": 2}
	sim.player.pos = sim.pocket_pos
	deck.refresh()
	check(deck.action.disabled, "no remote purchase")
	for viewport in [Vector2i(360, 740), Vector2i(844, 390), Vector2i(412, 915), Vector2i(1280, 720)]:
		ScreenKit.pinned = "touch" if viewport.x < 900 else "desk"
		root.size = viewport
		await settle(3)
		for tab in 3:
			deck.browse(tab)
			await settle()
			check(deck.action.disabled, "all trades require docking")
			var frame: Rect2 = hud.panel.get_global_rect()
			check(root.get_visible_rect().encloses(frame), "Spindle fits at %s" % viewport)
			for node in deck.get_children():
				if node.visible:
					check(frame.encloses(node.get_global_rect()), "Spindle control fits at %s" % viewport)
	await _tap_control(deck.close)
	Engine.time_scale = old_scale


func _touch() -> void:
	main.start_gauntlet("vesper")
	await settle(4)
	var strip = main.hud.strip
	for row in strip.chips:
		check(row.kind != "boat", "a phone shows orders, not the roster")
	check(strip.chips.size() == 8, "five orders, brake, track and the bus (%d)" % strip.chips.size())
	await click("power", "next")
	check(game.sim.helm.power != "balanced", "the bus key steps through the presets")
