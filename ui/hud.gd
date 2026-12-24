extends CanvasLayer

var root: Control
var helm_name: Label
var helm_flight: Label
var helm_zone: Label
var helm_cargo: Label
var helm_craft: Label
var banner: Label
var log_label: Label
var panel: PanelContainer
var panel_scroll: ScrollContainer
var panel_title: Label
var panel_body: Label
var hangar_box: VBoxContainer
var bay_box: VBoxContainer
var dossier_box: VBoxContainer
var pause_box: PanelContainer
var dead_box: PanelContainer
var panel_kind := ""
var hangar_rows: Dictionary = {}
var bay_preview: BayPreview
var install_button: Button
var bay_detail: Label
var dossier_timer := 0.0
var hold_button: Button
var claim_box: VBoxContainer
var city_box: VBoxContainer
var city_note: Label
var forge_buttons: Array = []
var city_buy_buttons: Array = []
var city_sell_buttons: Array = []
var claim_status: Label
var claim_board: Label
var contract_box: VBoxContainer
var contract_note: Label
var contract_bar: ProgressBar
var contract_accept: Button
var contract_turn: Button
var contract_leave: Button
var claim_buttons: Dictionary = {}
var fab_cards: Array[ModuleCard] = []
var refine_buttons: Array = []
var craft_buttons: Array = []
var sell_buttons: Array = []
var chandlery_note: Label
var pardon_row: HBoxContainer
var options_box: PanelContainer
var classic_button: Button
var free_button: Button
var view_note: Label
var view_extra: Label
var view_group := ButtonGroup.new()
var zoom_out_button: Button
var zoom_in_button: Button
var helm_readout: Control
var cluster
var strip := CommandStrip.new()
var hint: Label
var hail_box: PanelContainer
var hail_note: Label
var hail_pay: Button
var reseat_button: Button
var helm_rows: Array = []
var touch_pad: TouchPad
var full_button: Button
var combat_button: Button
var battle := preload("res://ui/battle_hud.gd").new()
var results: PanelContainer
var duel_title: Label
var duel_note: Label
var finish_at := -1.0
var campaign_actions: Array[Button] = []


func _ready() -> void:
	layer = 20
	root = Control.new()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = ThemeKit.build()
	add_child(root)
	battle.director = get_parent().sector.director
	root.add_child(battle)
	_build_helm()
	_build_panel()
	_build_pause()
	_build_dead()
	_build_options()
	_build_hail()
	hint = ThemeKit.label(
		"W/S thrust   A/D yaw   Q/E strafe   Space gun   LMB inspect   RMB use   MMB orbit   Wheel zoom    Esc pause",
		12,
		Color("c5cbd5")
	)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -34
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_stylebox_override("normal", _scrim())
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint)
	hold_button = ThemeKit.button("Hold")
	hold_button.pressed.connect(_toggle_pause)
	root.add_child(hold_button)
	full_button = ThemeKit.button("Full screen")
	full_button.pressed.connect(_toggle_fullscreen)
	root.add_child(full_button)
	combat_button = ThemeKit.button("Combat  [C]")
	combat_button.pressed.connect(_combat)
	root.add_child(combat_button)
	touch_pad = TouchPad.new()
	touch_pad.visible = false
	touch_pad.launch.connect(_touch_launch)
	touch_pad.use_focus.connect(_touch_use)
	touch_pad.zoom.connect(_press_zoom)
	root.add_child(touch_pad)
	cluster = preload("res://ui/helm_cluster.gd").new()
	cluster.command.connect(_on_cluster)
	root.add_child(cluster)
	strip.ordered.connect(_order)
	root.add_child(strip)
	root.move_child(strip, battle.get_index() + 1)
	_build_results()
	get_viewport().size_changed.connect(_fit)
	call_deferred("_fit")


func _place_log() -> void:
	if log_label == null:
		return
	var top := 168.0
	if helm_readout != null:
		var tall := maxf(helm_readout.size.y, helm_readout.get_combined_minimum_size().y)
		if tall > 1.0:
			top = helm_readout.position.y + tall + 8.0
	log_label.position = Vector2(12, top)


func _fit() -> void:
	var screen := get_viewport().get_visible_rect().size
	root.position = Vector2.ZERO
	root.size = screen
	if cluster != null:
		cluster.position = Vector2(8, screen.y - 198)
		cluster.size = Vector2(screen.x - 16, 188)
	if panel != null:
		# Keep the sheet clear of Hold, which sits on the top-right corner.
		panel.position = Vector2(screen.x - 436, 64)
		# Leave the last upgrade in the scroll area above the radar's hit box.
		panel.size = Vector2(420, cluster.position.y - panel.position.y - 8)
	if pause_box != null:
		pause_box.position = screen * 0.5 - Vector2(220, 160)
		pause_box.size = Vector2(440, 390)
	if dead_box != null:
		dead_box.position = screen * 0.5 - Vector2(220, 160)
		dead_box.size = Vector2(440, 330)
	full_button.text = ScreenKit.fullscreen_label()
	battle.fit(screen)
	battle.visible = Game.combat
	cluster.visible = not Game.combat
	helm_readout.visible = not Game.combat
	combat_button.visible = not Game.duel
	combat_button.text = "Helm  [C]" if Game.combat else "Combat  [C]"
	var scale := minf(2.45, ScreenKit.view_per_window()) if ScreenKit.wants_touch() else 1.0
	var right := screen.x - 16.0
	for button in [hold_button, full_button, combat_button]:
		button.add_theme_font_size_override("font_size", roundi(14 * scale))
		button.size = Vector2(84 if button == hold_button else 125, 40) * scale
		right -= button.size.x
		button.position = Vector2(right, 12)
		right -= 8
	if screen.y > screen.x:
		combat_button.position = Vector2(screen.x - combat_button.size.x - 16, hold_button.get_rect().end.y + 8)
	results.scale = Vector2.ONE * scale
	results.position = (screen - results.size * scale) * 0.5
	pause_box.scale = Vector2.ONE * minf(scale, (screen.y - 30.0) / pause_box.size.y)
	pause_box.position = (screen - pause_box.size * pause_box.scale) * 0.5
	if touch_pad != null:
		var show_touch := ScreenKit.wants_touch()
		touch_pad.visible = show_touch
		if show_touch and cluster != null:
			var floor_y := (battle.radar.y + (63 if battle.tall else -60)) * battle.unit
			touch_pad.fit(screen, floor_y if Game.combat else cluster.position.y, Game.combat)
		elif not show_touch:
			touch_pad.clear_helm()
	if options_box != null:
		options_box.custom_minimum_size = Vector2(520, 248)
		options_box.size = Vector2(520, 248)
		options_box.position = (screen - options_box.size) * 0.5
	if hail_box != null:
		hail_box.custom_minimum_size = Vector2(460, 0)
		hail_box.size = Vector2(460, 156)
		hail_box.position = Vector2(screen.x - 476, 60)
	if zoom_out_button != null:
		zoom_out_button.visible = false
		zoom_in_button.visible = false
	if hint != null:
		hint.offset_top = -222
		hint.offset_bottom = -200
	if log_label != null:
		log_label.size = Vector2(422, 0)
		_place_log()
	if hint != null:
		hint.visible = false
	if banner != null:
		banner.position = Vector2(450, 16)
		banner.size = Vector2(maxf(100, minf(720, screen.x - 850)), 48)


func _place_strip() -> void:
	battle.director.command_bounds = Rect2()
	var screen := root.size
	strip.left = 12.0
	if ScreenKit.wants_touch() and screen.x > screen.y:
		# A phone on its side: the stick owns the left edge, so the orders
		# hang under the top-right buttons, clear of the gun column.
		var unit: float = battle.unit if Game.combat else clampf(ScreenKit.view_per_window(), 1.0, 2.4)
		var edge := 16.0 if Game.combat else ScreenKit.finger() * 1.6
		strip.left = maxf(12.0, (screen.x - edge) / unit - 5 * 77.0 - 26.0)
		strip.fit(screen, unit, Game.combat, hold_button.get_rect().end.y + (44.0 * unit if Game.combat else 10.0), screen.y, Vector2.ZERO)
		if Game.combat and not strip.chips.is_empty():
			var bounds: Rect2 = strip.chips.front().rect
			for chip in strip.chips:
				bounds = bounds.merge(chip.rect)
			battle.director.command_bounds = Rect2(bounds.position * unit, bounds.size * unit).grow(4.)
		return
	if Game.combat:
		var keys: Rect2 = battle.slots.get("lock", Rect2())
		var roof := (112.0 if not battle.tall else 176.0) * battle.unit
		var low: float = (battle.radar.y - 66.0) * battle.unit
		strip.fit(screen, battle.unit, true, roof, low, Vector2(keys.position.x, battle.slots.pivot.position.y - 33.0) * battle.unit)
		return
	var scale := clampf(ScreenKit.view_per_window(), 1.0, 2.4) if ScreenKit.wants_touch() else 1.0
	var top := log_label.position.y + (log_label.size.y + 10.0 if log_label.visible else 0.0)
	var bottom: float = cluster.position.y
	var room := screen.x - (436.0 if panel.visible else 0.0)
	var x := maxf(260.0, (room - strip.bar_width()) * 0.5)
	strip.fit(screen, scale, false, top, bottom - 8.0, Vector2(x, bottom - 38.0), room - x - 8.0)


func _combat() -> void:
	if Game.paused or Game.duel or Game.sim == null:
		return
	_close_panel()
	options_box.hide()
	get_parent().sector.set_combat(not Game.combat)
	_fit()


func _build_results() -> void:
	results = _center_card("")
	results.hide()
	results.size = Vector2(440, 300)
	var box := results.get_child(0)
	duel_title = box.get_child(0)
	duel_note = ThemeKit.label("Practice duel complete. Your campaign log is unchanged.", 16, Color("8ec4d4"))
	box.add_child(duel_note)
	var retry := ThemeKit.button("Rematch")
	retry.pressed.connect(get_parent().restart_fight)
	box.add_child(retry)
	var leave := ThemeKit.button("Return to title")
	leave.pressed.connect(_menu)
	box.add_child(leave)


func _duel_ended() -> bool:
	if not Game.fight_over():
		return false
	if finish_at < 0:
		# Give a final hull breakup time to play, even when the last wave
		# has already removed its actors. Keep a short wait for a quiet win.
		finish_at = Game.sim.time + 1.25
		for blast in Game.sim.blasts:
			if blast.life >= 1.0:
				finish_at = maxf(finish_at, Game.sim.time + minf(2.75, blast.life - blast.age + 0.2))
	if Game.sim.time >= finish_at:
		duel_title.text = "Victory  /  Violet Fang down" if Game.sim.player.alive else "Defeat  /  hull lost"
		duel_note.text = "Practice duel complete. Your campaign log is unchanged."
		if not Game.sim.gauntlet.is_empty():
			_score_gauntlet(Game.sim.gauntlet)
		results.show()
		Game.paused = true
	return true


func _score_gauntlet(run: Dictionary) -> void:
	var won := str(run.state) == "won"
	duel_title.text = "Gauntlet broken" if won else "Hull lost on wave %d" % int(run.wave)
	var clock := int(run.time)
	var home := 0
	for item in Game.sim.craft:
		home += 0 if str(item.state) == "lost" else 1
	duel_note.text = "%d kills in %d:%02d. %d of %d boats came home. Hull %d%%. Your campaign log is unchanged." % [
		int(run.kills), clock / 60, clock % 60, home, Game.sim.craft.size(),
		int(100.0 * float(Game.sim.player.hp) / float(Game.sim.player.max_hp)),
	]


## Keys, the strip and the hangar sheet all give orders through here.
func _order(kind: String, value: String) -> void:
	if Game.sim == null or Game.paused or battle.director.blocked and Game.combat:
		return
	match kind:
		"wing":
			Game.orders.wing = value
		"power":
			Game.orders.power = value
		"cruise", "course", "track":
			Game.orders[kind + "_toggle"] = true
		"boat":
			for item in Game.sim.craft:
				if str(item.uid) != value:
					continue
				if str(item.state) == "docked":
					_launch(str(item.def_id))
				elif str(item.state) != "lost":
					_recall_uid(value)


const ORDER_KEYS := {
	KEY_T: ["wing", "attack"], KEY_Y: ["wing", "escort"], KEY_U: ["wing", "hold"],
	KEY_R: ["wing", "recall"], KEY_L: ["wing", "scramble"], KEY_V: ["track", ""],
	KEY_Z: ["cruise", ""], KEY_G: ["course", ""],
	KEY_7: ["power", "guns"], KEY_8: ["power", "drives"], KEY_9: ["power", "screens"], KEY_0: ["power", "balanced"],
}


func _process(_delta: float) -> void:
	if Game.mode != "sector" or Game.sim == null:
		return
	var ended := _duel_ended()
	var blocked: bool = ended or Game.paused or Game.sim.hail_open or options_box.visible or panel.visible
	if battle.director.blocked != blocked:
		battle.director.blocked = blocked
		battle.director.cancel()
	if Game.combat:
		log_label.hide()
	else:
		_refresh_helm()
	if full_button != null:
		full_button.text = ScreenKit.fullscreen_label()
	touch_pad.visible = ScreenKit.wants_touch() and not blocked
	strip.visible = not ended and not options_box.visible and not pause_box.visible
	_place_strip()
	if cluster.visible:
		cluster.read(Game.sim)
	if ended:
		return
	var want := str(Game.sim.ui_open)
	if want != "":
		Game.sim.ui_open = ""
		_open(want)
	if banner != null:
		var text := ""
		if Game.sim.banner != "" and Game.sim.banner_t < 9.0:
			text = Game.sim.banner
		if not Game.combat and Game.sim.salvo.notice_time > 0 and Game.sim.salvo.notice == "INCOMING MISSILES":
			text = "Incoming missiles! Open Combat [C] to shield or boost."
		banner.text = text
		banner.visible = text != "" and not bool(Game.sim.hail_open) and not Game.duel
	_refresh_hail()
	if not Game.sim.player.alive:
		dead_box.show()
		pause_box.hide()
		Game.paused = true
	elif dead_box.visible and Game.sim.player.alive:
		dead_box.hide()
	if panel_kind == "hangar":
		_refresh_hangar()
	elif panel_kind == "dossier":
		dossier_timer -= _delta
		if dossier_timer <= 0.0:
			dossier_timer = 0.35
			_fill_dossier()
	elif panel_kind == "heat":
		panel_body.text = _heat_text()
	elif panel_kind == "quest":
		panel_body.text = _quest_text()
		_refresh_contract()
	elif panel_kind == "claim":
		_refresh_claim()
	elif panel_kind == "bay":
		_refresh_bay_text()
	elif panel_kind == "city":
		_refresh_city()


func _input(event: InputEvent) -> void:
	if Game.mode != "sector" or not (event is InputEventMouseButton) or not event.pressed:
		return
	var button := event as InputEventMouseButton
	var up := button.button_index == MOUSE_BUTTON_WHEEL_UP
	var down := button.button_index == MOUSE_BUTTON_WHEEL_DOWN
	if not up and not down:
		return
	if menu_wheel(button.position, up):
		get_viewport().set_input_as_handled()


func menu_wheel(screen_pos: Vector2, up: bool) -> bool:
	if _over(options_box, screen_pos) or _over(pause_box, screen_pos) or _over(dead_box, screen_pos) or _over(hail_box, screen_pos):
		return true
	if not _over(panel, screen_pos):
		return false
	if panel_scroll != null:
		var bar := panel_scroll.get_v_scroll_bar()
		var step := 64
		var next := int(panel_scroll.scroll_vertical) + (-step if up else step)
		panel_scroll.scroll_vertical = clampi(next, 0, int(bar.max_value))
	return true


func _over(node: Control, screen_pos: Vector2) -> bool:
	return node != null and node.visible and node.get_global_rect().has_point(screen_pos)


func _unhandled_input(event: InputEvent) -> void:
	if Game.mode != "sector" or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: Key = (event as InputEventKey).keycode
	if results.visible or finish_at >= 0:
		get_viewport().set_input_as_handled()
		return
	if key == KEY_ESCAPE:
		if options_box != null and options_box.visible:
			options_box.hide()
		elif panel_kind != "":
			_close_panel()
		elif Game.combat and battle.director.weapon != "pivot":
			battle.director.cancel()
		elif Game.sim != null and Game.sim.player.alive:
			_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if key == KEY_C:
		_combat()
		get_viewport().set_input_as_handled()
		return
	if ORDER_KEYS.has(key) and not Game.paused:
		_order(ORDER_KEYS[key][0], ORDER_KEYS[key][1])
		get_viewport().set_input_as_handled()
		return
	if Game.combat and not Game.sim.hail_open:
		# In battle D is yaw, F is the shield, and 1–4 select guns.
		return
	if key == KEY_O:
		_toggle_options()
		get_viewport().set_input_as_handled()
		return
	if Game.sim != null and bool(Game.sim.hail_open) and key in [KEY_4, KEY_KP_4, KEY_5, KEY_KP_5, KEY_6, KEY_KP_6]:
		if key in [KEY_4, KEY_KP_4]:
			Game.sim.answer_hail("submit")
		elif key in [KEY_5, KEY_KP_5]:
			Game.sim.answer_hail("pay")
		else:
			Game.sim.answer_hail("refuse")
		get_viewport().set_input_as_handled()
		return
	if Game.paused:
		return
	match key:
		KEY_B:
			_toggle("bay")
		KEY_H:
			_toggle("hangar")
		KEY_I:
			_toggle("dossier")
		KEY_F:
			_toggle("heat")
		KEY_J:
			_toggle("quest")
		KEY_K:
			_toggle("claim")
		KEY_TAB:
			if Game.sim != null:
				Game.sim.cycle_target()
		KEY_1, KEY_KP_1:
			_launch("survey_probe")
		KEY_2, KEY_KP_2:
			_launch("harvest_drone")
		KEY_3, KEY_KP_3:
			_launch(_boat_id())
		KEY_F5:
			_save()
		KEY_F9:
			_load()
		_:
			return
	get_viewport().set_input_as_handled()


func _scrim(accent := Color("58cced")) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("04101ede")
	style.border_color = accent
	style.border_width_left = 3
	style.set_content_margin_all(11)
	return style


func _build_helm() -> void:
	var readout := PanelContainer.new()
	helm_readout = readout
	readout.visible = true
	readout.position = Vector2(12, 10)
	readout.add_theme_stylebox_override("panel", _scrim())
	readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(readout)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(400, 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	readout.add_child(box)
	helm_name = ThemeKit.label("DARK SECTOR", 18, Color("74e7ff"))
	helm_name.add_theme_font_override("font", ThemeKit.CONSOLE)
	helm_flight = ThemeKit.label("", 15, Color("e7f7ff"))
	helm_zone = ThemeKit.label("", 14, Color("8ec4d4"))
	helm_cargo = ThemeKit.label("", 14, Color("b7e7f2"))
	helm_craft = ThemeKit.label("", 14, Color("7ed4e6"))
	helm_craft.custom_minimum_size = Vector2(400, 0)
	box.add_child(helm_name)
	box.add_child(helm_flight)
	box.add_child(helm_zone)
	box.add_child(helm_cargo)
	box.add_child(helm_craft)
	var row_a := _action_row([["Build", "bay"], ["Hangar", "hangar"], ["Dossier", "dossier"], ["Home", "claim"]])
	var row_b := _action_row([["Heat", "heat"], ["Quests", "quest"], ["Options", "options"]])
	row_a.visible = false
	row_b.visible = false
	helm_rows = [row_a, row_b]
	box.add_child(row_a)
	box.add_child(row_b)
	zoom_out_button = ThemeKit.button("Zoom out")
	zoom_out_button.pressed.connect(_press_zoom.bind(-1.0))
	zoom_in_button = ThemeKit.button("Zoom in")
	zoom_in_button.pressed.connect(_press_zoom.bind(1.0))
	root.add_child(zoom_out_button)
	root.add_child(zoom_in_button)
	banner = ThemeKit.label("", 16, Color("5ad7f0"))
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner)
	log_label = ThemeKit.label("", 14, Color("d9d5cd"))
	log_label.add_theme_stylebox_override("normal", _scrim(Color("ffbd72")))
	log_label.grow_vertical = Control.GROW_DIRECTION_END
	log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(log_label)


func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ThemeKit.glass())
	panel.visible = false
	panel.custom_minimum_size = Vector2(420, 400)
	root.add_child(panel)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(box)
	var bar := HBoxContainer.new()
	box.add_child(bar)
	panel_title = ThemeKit.heading("", 18)
	panel_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel_title.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bar.add_child(panel_title)
	var close := ThemeKit.button("Close")
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.pressed.connect(_close_panel)
	bar.add_child(close)
	var scroll := ScrollContainer.new()
	panel_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.custom_minimum_size = Vector2(360, 0)
	scroll.add_child(inner)
	contract_box = VBoxContainer.new()
	contract_box.visible = false
	contract_box.add_theme_constant_override("separation", 6)
	inner.add_child(contract_box)
	contract_box.add_child(ThemeKit.label("Latch contract", 16, Color("5ad7f0")))
	contract_note = ThemeKit.label("", 14, Color("d7e6c8"))
	contract_box.add_child(contract_note)
	contract_bar = ProgressBar.new()
	contract_bar.min_value = 0
	contract_bar.max_value = 1
	contract_bar.value = 0
	contract_bar.show_percentage = false
	contract_bar.custom_minimum_size = Vector2(0, 16)
	contract_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track := StyleBoxFlat.new()
	track.bg_color = Color("0b1c28")
	track.border_color = Color("3ec8e0")
	track.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("3ec8e0")
	contract_bar.add_theme_stylebox_override("background", track)
	contract_bar.add_theme_stylebox_override("fill", fill)
	contract_box.add_child(contract_bar)
	contract_accept = ThemeKit.button("Take the contract")
	contract_accept.pressed.connect(_contract.bind("accept"))
	contract_box.add_child(contract_accept)
	contract_turn = ThemeKit.button("Turn it in")
	contract_turn.pressed.connect(_contract.bind("turn"))
	contract_box.add_child(contract_turn)
	contract_leave = ThemeKit.button("Leave the contract")
	contract_leave.pressed.connect(_contract.bind("leave"))
	contract_box.add_child(contract_leave)
	panel_body = ThemeKit.label("", 14)
	panel_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(panel_body)
	pardon_row = HBoxContainer.new()
	pardon_row.visible = false
	pardon_row.add_theme_constant_override("separation", 6)
	inner.add_child(pardon_row)
	var compact := ThemeKit.button("Pardon the Compact")
	compact.pressed.connect(_pardon.bind("vellum_compact"))
	pardon_row.add_child(compact)
	var keel := ThemeKit.button("Pardon Red Keel")
	keel.pressed.connect(_pardon.bind("red_keel"))
	pardon_row.add_child(keel)
	bay_box = VBoxContainer.new()
	bay_box.visible = false
	inner.add_child(bay_box)
	hangar_box = VBoxContainer.new()
	hangar_box.visible = false
	inner.add_child(hangar_box)
	dossier_box = VBoxContainer.new()
	dossier_box.visible = false
	inner.add_child(dossier_box)
	_build_claim_box(inner)
	city_box = VBoxContainer.new()
	city_box.visible = false
	inner.add_child(city_box)


func _build_pause() -> void:
	pause_box = _center_card("Paused")
	pause_box.visible = false
	var resume := ThemeKit.button("Resume the helm")
	resume.pressed.connect(_toggle_pause)
	var save := ThemeKit.button("Write the log")
	save.pressed.connect(_save)
	var load := ThemeKit.button("Read the log")
	load.pressed.connect(_load)
	campaign_actions.assign([save, load])
	var full := ThemeKit.button("Full screen")
	full.pressed.connect(_toggle_fullscreen)
	var menu := ThemeKit.button("Leave the Reach")
	menu.pressed.connect(_menu)
	var box := pause_box.get_child(0)
	box.add_child(resume)
	box.add_child(save)
	box.add_child(load)
	box.add_child(full)
	box.add_child(menu)


func _build_dead() -> void:
	dead_box = _center_card("The keel is a wreck")
	dead_box.visible = false
	var note := ThemeKit.label("Your agent id is still on the wreck. Load an earlier log, or leave and take a new keel. The Reach keeps the wreck either way.", 14)
	note.custom_minimum_size = Vector2(360, 0)
	var load := ThemeKit.button("Read the log")
	load.pressed.connect(_load)
	var menu := ThemeKit.button("Leave the Reach")
	menu.pressed.connect(_menu)
	var box := dead_box.get_child(0)
	box.add_child(note)
	box.add_child(load)
	box.add_child(menu)


func _action_row(items: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for item in items:
		var button := ThemeKit.button(str(item[0]))
		button.custom_minimum_size = Vector2(0, 32)
		var kind := str(item[1])
		if kind == "options":
			button.pressed.connect(_toggle_options)
		else:
			button.pressed.connect(_toggle.bind(kind))
		row.add_child(button)
	return row


func _on_cluster(action: String, id: String) -> void:
	match action:
		"options":
			_toggle_options()
		"cycle":
			if Game.sim != null:
				Game.sim.cycle_target()
		"lock":
			if Game.sim != null:
				Game.sim.lock_actor(id)
		"zoom_out":
			_press_zoom(-1.0)
		"zoom_in":
			_press_zoom(1.0)
		_:
			_toggle(action)


func _toggle_fullscreen() -> void:
	ScreenKit.toggle_fullscreen()
	if full_button != null:
		full_button.text = ScreenKit.fullscreen_label()


func _touch_launch(def_id: String) -> void:
	if def_id == "":
		def_id = _boat_id()
	_launch(def_id)


func _touch_use() -> void:
	var world := get_parent().get_node_or_null("Sector")
	if world != null and world.has_method("queue_verb"):
		world.queue_verb("use")


func _press_zoom(direction: float) -> void:
	var world := get_parent().get_node_or_null("Sector")
	if world != null and world.has_method("_zoom"):
		world._zoom(direction)


func _build_options() -> void:
	options_box = _center_card("Options")
	options_box.visible = false
	options_box.custom_minimum_size = Vector2(520, 260)
	var box: VBoxContainer = options_box.get_child(0)
	box.add_child(ThemeKit.label("View", 16, Color("8ec4d4")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	classic_button = _view_choice("Classic")
	free_button = _view_choice("Free orbit")
	row.add_child(classic_button)
	row.add_child(free_button)
	view_note = ThemeKit.label("", 14, Color("b7ab96"))
	view_note.autowrap_mode = TextServer.AUTOWRAP_OFF
	view_note.custom_minimum_size = Vector2(460, 22)
	box.add_child(view_note)
	view_extra = ThemeKit.label("", 14, Color("b7ab96"))
	view_extra.autowrap_mode = TextServer.AUTOWRAP_OFF
	view_extra.custom_minimum_size = Vector2(460, 22)
	box.add_child(view_extra)
	var close := ThemeKit.button("Close")
	close.pressed.connect(func(): options_box.hide())
	box.add_child(close)
	_plain(options_box)
	options_box.custom_minimum_size = Vector2(520, 230)
	_paint_views()


func _plain(node: Node) -> void:
	if node is Label:
		var label := node as Label
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_text = true
		if label.custom_minimum_size.y < 18.0:
			label.custom_minimum_size = Vector2(460, 24)
	for child in node.get_children():
		_plain(child)


func _view_choice(label: String) -> Button:
	var button := ThemeKit.button(label)
	button.toggle_mode = true
	button.button_group = view_group
	var mode := "free" if label == "Free orbit" else "classic"
	button.toggled.connect(func(on: bool) -> void:
		if on:
			_set_view(mode)
	)
	return button


func _toggle_options() -> void:
	options_box.visible = not options_box.visible
	if options_box.visible:
		_paint_views()


func _set_view(mode: String) -> void:
	Game.view = "free" if mode == "free" else "classic"
	var world := get_parent().get_node_or_null("Sector")
	if Game.view == "classic" and world != null and world.cam.mode == "orbit":
		world.cam.pitch = world.cam.PITCH
	_paint_views()


func _paint_views() -> void:
	if classic_button == null:
		return
	classic_button.set_pressed_no_signal(Game.view != "free")
	free_button.set_pressed_no_signal(Game.view == "free")
	if Game.view == "free":
		view_note.text = "Drag to turn and tilt."
		view_extra.text = "Zoom out pulls back until the belts read as a chart."
	else:
		view_note.text = "Published helm. Backtick cycles orbit, chase and tactical."
		view_extra.text = "Zoom out still pulls back until the Reach reads as a sector."


func _center_card(title: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 300)
	root.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	box.add_child(ThemeKit.label(title, 22, Color("e7f7ff")))
	return card


func _refresh_helm() -> void:
	var sim = Game.sim
	var hull: Dictionary = sim.defs.ships[sim.player.class_id]
	var stats := Fit.stats(sim.defs, sim.player)
	var zone: String = sim.zone_at(sim.player.pos)
	var zoom_word := str(get_parent().sector.cam.mode).capitalize()
	if Game.view == "free":
		zoom_word = "Free orbit"
	if Game.zoom < 0.28:
		zoom_word = "Sector" if Game.view != "free" else "Free orbit · sector"
	helm_name.text = "%s   /   %s      hull %d/%d" % [
		str(hull.callsign).to_upper(),
		str(hull.class_name).to_upper(),
		int(sim.player.hp),
		int(sim.player.max_hp),
	]
	var keel := "   /   Keel strain" if stats.keel_warn else ""
	var shear := _shear_line(sim)
	helm_flight.text = "%d m/s    yaw %.0f°/s    %s    sig %s    %s%s%s" % [
		int(sim.player.vel.length()),
		stats.yaw_deg,
		_mass_line(stats),
		stats.signature_word,
		zoom_word,
		keel,
		shear,
	]
	var heat := float(sim.heat.get("vellum_compact", 0.0))
	helm_zone.text = "%s\nCompact heat %s (%.0f)" % [sim.zone_label(zone), HeatWords.word(heat), heat]
	helm_cargo.text = _cargo_line(sim, stats)
	var job := Contracts.helm_line(sim)
	helm_craft.text = _craft_line(sim) + _gather_line(sim) + (("    " + job) if job != "" else "")
	_place_log()
	var bits: Array = []
	for line in sim.lines:
		# One line is news. The one before it stays only while it is still fresh.
		if float(line.age) < (18.0 if bits.is_empty() else 5.0):
			bits.append(str(line.text))
			if bits.size() == 2:
				break
	log_label.visible = not bits.is_empty()
	var recent := "\n".join(bits)
	if log_label.text != recent:
		log_label.text = recent
		log_label.size.y = 0
		_place_log()


func _shear_line(sim) -> String:
	var sheared: Array = sim.player.get("sheared", [])
	if sheared.is_empty():
		if float(sim.hail_hold) > 0.05:
			return "    guns cold %.0fs" % ceil(float(sim.hail_hold))
		return ""
	var names: Array = []
	for module_id in sheared:
		names.append(str(sim.defs.modules.get(module_id, {}).get("name", module_id)))
	return "    sheared: %s" % ", ".join(names)


func _mass_line(stats: Dictionary) -> String:
	var mass := float(stats.mass)
	var base := float(stats.base_mass)
	if mass > base * 1.2:
		return "heavy %.0f t" % mass
	if mass > base * 1.08:
		return "loaded %.0f t" % mass
	return "mass %.0f t" % mass


func _cargo_line(sim, stats: Dictionary) -> String:
	var purse := int(sim.player.get("scrip", 0))
	if sim.player.cargo.is_empty():
		return "Hold empty.  0/%d    scrip %d" % [int(stats.cargo_cap), purse]
	var parts: Array = []
	for id in sim.player.cargo.keys():
		parts.append("%s ×%d" % [sim.resource_name(str(id)), int(sim.player.cargo[id])])
	return "%s    %d/%d    scrip %d" % ["   ".join(parts), Fit.cargo_used(sim.player), int(stats.cargo_cap), purse]


func _gather_line(sim) -> String:
	if not sim.defs.has("harvest"):
		return ""
	if bool(sim.gather.get("active", false)):
		var node := PlasmaHarvest.by_id(sim, str(sim.gather.get("target", "")))
		if node.is_empty():
			return ""
		return "    Plasma on %s  %d%%  (%d left)" % [
			node.name,
			int(float(sim.gather.progress) * 100.0),
			PlasmaHarvest.remaining(node),
		]
	var hover: Dictionary = sim.hover
	if not hover.is_empty():
		return "    " + _cursor_line(sim, hover)
	if str(sim.aim_id) == "":
		return ""
	var hovered := PlasmaHarvest.by_id(sim, str(sim.aim_id))
	if hovered.is_empty():
		return ""
	return "    Cursor: %s ×%d — right-click to cut" % [hovered.name, PlasmaHarvest.remaining(hovered)]


func _cursor_line(sim, hit: Dictionary) -> String:
	match str(hit.kind):
		"node":
			var node := PlasmaHarvest.by_id(sim, str(hit.id))
			if node.is_empty():
				return "Cursor: %s" % hit.name
			return "Cursor: %s ×%d — right-click to cut" % [node.name, PlasmaHarvest.remaining(node)]
		"planet":
			return "Cursor: %s — right-click to send a craft" % hit.name
		"wreck":
			return "Cursor: %s — right-click to strip" % hit.name
		"actor":
			return "Cursor: %s — right-click to send the wing" % hit.name if not Wing.boats(sim).is_empty() else "Cursor: %s — left-click to read, guns stay on Space" % hit.name
		"craft":
			return "Cursor: %s — right-click to recall" % hit.name
		"keel":
			return "Cursor: your keel — right-click to open Build"
		"star":
			return "Cursor: Ash Lamp"
		"latch":
			return "Cursor: Hollow Latch — right-click for the homestead"
		"city":
			return "Cursor: The Spindle — right-click for the market and the forge"
	return "Cursor: %s" % str(hit.get("name", ""))


func _craft_line(sim) -> String:
	var bits: Array = []
	for item in sim.craft:
		if str(item.state) == "docked":
			continue
		bits.append("%s %s" % [item.name, item.state])
	if bits.is_empty():
		return "Hangar sealed. Craft are aboard."
	return "Out: " + "   ".join(bits)


func _open(kind: String) -> void:
	if panel_kind == kind and panel != null and panel.visible:
		return
	_toggle(kind)


func _toggle(kind: String) -> void:
	if panel_kind == kind:
		_close_panel()
		return
	panel_kind = kind
	panel.show()
	panel_body.visible = kind in ["heat", "quest"]
	if pardon_row != null:
		pardon_row.visible = kind == "heat"
	if contract_box != null:
		contract_box.visible = kind == "quest"
	bay_box.visible = kind == "bay"
	hangar_box.visible = kind == "hangar"
	dossier_box.visible = kind == "dossier"
	claim_box.visible = kind == "claim"
	if city_box != null:
		city_box.visible = kind == "city"
	match kind:
		"bay":
			panel_title.text = "Build"
			_build_bay()
		"hangar":
			panel_title.text = "Hangar"
			_build_hangar()
		"dossier":
			panel_title.text = "Scan dossier"
			_fill_dossier()
		"heat":
			panel_title.text = "Heat and memory"
			panel_body.text = _heat_text()
		"quest":
			panel_title.text = "Quest log"
			panel_body.text = _quest_text()
			_refresh_contract()
		"claim":
			panel_title.text = "Homestead"
			_refresh_claim()
		"city":
			panel_title.text = "The Spindle"
			_build_city()


func _close_panel() -> void:
	panel_kind = ""
	panel.hide()


func _toggle_pause() -> void:
	if Game.sim == null or not Game.sim.player.alive or finish_at >= 0:
		return
	Game.paused = not Game.paused
	pause_box.visible = Game.paused
	if Game.paused:
		_close_panel()
		Game.cloud_save()


func _goods_button(caption: String, id: String) -> Button:
	var button := ThemeKit.button(caption)
	button.icon = SectorArt.texture(id)
	button.add_theme_constant_override("icon_max_width", 42)
	button.add_theme_constant_override("h_separation", 10)
	return button


func _build_city() -> void:
	for child in city_box.get_children():
		child.queue_free()
	city_note = ThemeKit.label("", 14, Color("8ec4d4"))
	city_box.add_child(city_note)
	city_box.add_child(ThemeKit.label("Market", 16, Color("e7f7ff")))
	city_box.add_child(ThemeKit.label("The deck buys what you carry and sells forge stock at three times the board.", 13, Color("8d826c")))
	city_buy_buttons = []
	city_sell_buttons = []
	for mat_id in ["iron", "steel", "aluminum", "platinum", "titanium"]:
		var buy := ThemeKit.button("Buy")
		buy.set_meta("mat_id", mat_id)
		buy.pressed.connect(_on_city_buy.bind(mat_id))
		city_box.add_child(buy)
		city_buy_buttons.append(buy)
	var sim = Game.sim
	if sim != null and sim.defs.has("harvest"):
		for mat_id in sim.defs.harvest.get("prices", {}).keys():
			var sell := ThemeKit.button("Sell")
			sell.set_meta("mat_id", str(mat_id))
			sell.pressed.connect(_on_city_sell.bind(str(mat_id)))
			city_box.add_child(sell)
			city_sell_buttons.append(sell)
	city_box.add_child(ThemeKit.label("Forge", 16, Color("e7f7ff")))
	city_box.add_child(ThemeKit.label("Metals from the dark go in. Iron, steel, aluminum, platinum, and titanium come out.", 13, Color("8d826c")))
	forge_buttons = []
	if sim != null:
		for recipe in sim.defs.harvest.get("forge", []):
			var button := ThemeKit.button("Forge")
			button.set_meta("recipe_id", str(recipe.id))
			button.pressed.connect(_on_forge.bind(str(recipe.id)))
			city_box.add_child(button)
			forge_buttons.append(button)
	_refresh_city()


func _refresh_city() -> void:
	var sim = Game.sim
	if sim == null or city_note == null or not is_instance_valid(city_note):
		return
	var here := sim.in_city()
	var where := "Keel is on the Spindle deck." if here else "Fly into the city, sunward of Cinder, and right-click the Spindle."
	city_note.text = "%s  Purse %d scrip. Hold %d/%d." % [
		where, int(sim.player.get("scrip", 0)), Fit.cargo_used(sim.player), int(Fit.stats(sim.defs, sim.player).cargo_cap)
	]
	for button in city_buy_buttons:
		if not is_instance_valid(button):
			continue
		var mat_id := str(button.get_meta("mat_id"))
		var price := PlasmaHarvest.price_of(sim, mat_id) * 3
		button.text = "Buy %s  (%d scrip)" % [sim.resource_name(mat_id), price]
		button.disabled = not here or price <= 0 or int(sim.player.get("scrip", 0)) < price
	for button in city_sell_buttons:
		if not is_instance_valid(button):
			continue
		var mat_id := str(button.get_meta("mat_id"))
		var have := int(sim.player.cargo.get(mat_id, 0))
		var price := PlasmaHarvest.price_of(sim, mat_id)
		button.visible = have > 0
		button.text = "Sell %s ×%d  (+%d scrip)" % [sim.resource_name(mat_id), have, price * have]
		button.disabled = not here or have <= 0
	for button in forge_buttons:
		if not is_instance_valid(button):
			continue
		var recipe_id := str(button.get_meta("recipe_id"))
		var recipe := PlasmaHarvest._forge_recipe(sim, recipe_id)
		if recipe.is_empty():
			continue
		var out_id := str(recipe.get("out", recipe_id))
		var making := _job_is("forge", recipe_id)
		if making:
			button.text = "Forging %s  %d%%" % [sim.resource_name(out_id), _job_percent()]
		else:
			var count := int(recipe.get("yield", 1))
			var noun := sim.resource_name(out_id)
			if count > 1:
				noun = "%d %s" % [count, noun]
			button.text = "Forge %s  (%s)" % [noun, ", ".join(_cost_bits(sim, recipe.get("cost", {})))]
		button.disabled = not here or making or _bay_busy() or not _can_pay(sim, recipe.get("cost", {}))


func _on_city_buy(mat_id: String) -> void:
	if Game.sim == null:
		return
	PlasmaHarvest.city_buy(Game.sim, mat_id)
	_refresh_city()


func _on_city_sell(mat_id: String) -> void:
	if Game.sim == null:
		return
	PlasmaHarvest.city_sell(Game.sim, mat_id)
	_refresh_city()


func _on_forge(recipe_id: String) -> void:
	if Game.sim == null:
		return
	PlasmaHarvest.start_forge(Game.sim, recipe_id)
	_refresh_city()


func _build_bay() -> void:
	for child in bay_box.get_children():
		child.queue_free()
	var sim = Game.sim
	bay_preview = BayPreview.new()
	bay_detail = ThemeKit.label("", 14)
	bay_box.add_theme_constant_override("separation", 7)
	bay_box.add_child(bay_preview)
	bay_box.add_child(bay_detail)
	install_button = ThemeKit.primary("Bolt")
	install_button.pressed.connect(_on_install)
	bay_box.add_child(install_button)
	reseat_button = ThemeKit.button("Reseat sheared parts")
	reseat_button.pressed.connect(_on_reseat)
	bay_box.add_child(reseat_button)
	bay_box.add_child(ThemeKit.label("Bolted means bolted. There is no crane aboard to pull a module off.", 13, Silhouette.STEEL))
	bay_box.add_child(ThemeKit.label("Spend what is in the hold here. Pour a synthetic, fabricate a part, or lay a boat.", 14, Color("e7f7ff")))
	fab_cards = []
	refine_buttons = []
	craft_buttons = []
	sell_buttons = []
	chandlery_note = null
	if sim.defs.has("harvest"):
		bay_box.add_child(ThemeKit.label("Refinery", 16, Color("e7f7ff")))
		bay_box.add_child(ThemeKit.label("Raw stock goes in. A synthetic comes out. One pour at a time.", 13, Color("8d826c")))
		for recipe in sim.defs.harvest.get("synthetics", []):
			var pour := _goods_button("Pour", recipe.id)
			pour.set_meta("recipe_id", str(recipe.id))
			pour.pressed.connect(_on_refine.bind(str(recipe.id)))
			bay_box.add_child(pour)
			refine_buttons.append(pour)
		bay_box.add_child(ThemeKit.label("FABRICATOR", 16, Silhouette.CYAN))
		for recipe in sim.defs.harvest.recipes:
			var card := ModuleCard.new(recipe, panel_scroll)
			card.action.pressed.connect(_on_fabricate.bind(str(recipe.id)))
			bay_box.add_child(card)
			fab_cards.append(card)
		bay_box.add_child(ThemeKit.label("Boat yard", 16, Color("e7f7ff")))
		bay_box.add_child(ThemeKit.label("A pathfinder ranges ahead. A prospector cuts belt ore and comes home.", 13, Color("8d826c")))
		for recipe in sim.defs.harvest.get("craft_recipes", []):
			var lay := ThemeKit.button("Lay")
			lay.set_meta("recipe_id", str(recipe.craft))
			lay.pressed.connect(_on_lay.bind(str(recipe.craft)))
			bay_box.add_child(lay)
			craft_buttons.append(lay)
		bay_box.add_child(ThemeKit.label("Chandlery", 16, Color("e7f7ff")))
		chandlery_note = ThemeKit.label("", 13, Color("8d826c"))
		bay_box.add_child(chandlery_note)
		for mat_id in sim.defs.harvest.get("prices", {}).keys():
			var sell := _goods_button("Sell", mat_id)
			sell.set_meta("mat_id", str(mat_id))
			sell.pressed.connect(_on_sell.bind(str(mat_id)))
			bay_box.add_child(sell)
			sell_buttons.append(sell)
	var crew_lines: Array = []
	for person in sim.player.crew:
		crew_lines.append("%s — %s" % [person.name, person.skill])
	bay_box.add_child(ThemeKit.label("Crew\n" + "\n".join(crew_lines), 14, Color("8ec4d4")))
	bay_box.add_child(ThemeKit.label("The plasma gatherer is fitted. Left-click to look. Right-click a rock, torn plate, or abandoned hull. Fabricated parts stay on the keel.", 13, Color("8d826c")))
	# Long recipe costs must not widen the scroll area and crop the ship preview.
	for button in refine_buttons + craft_buttons + sell_buttons:
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_refresh_bay_text()


func _refresh_bay_text() -> void:
	if bay_detail == null or not is_instance_valid(bay_detail):
		return
	var sim = Game.sim
	var yard: Array = sim.player.yard
	var module_id := "" if yard.is_empty() else str(yard[0])
	bay_preview.refresh(sim.player, module_id)
	var bolted: Array = []
	var sheared: Array = sim.player.get("sheared", [])
	for installed in sim.player.modules:
		var part := str(sim.defs.modules[installed].name)
		if sheared.has(installed):
			part += " (sheared)"
		bolted.append(part)
	var lines: Array = []
	if not bolted.is_empty():
		lines.append("Bolted: %s." % ", ".join(bolted))
	install_button.visible = not yard.is_empty()
	if not yard.is_empty():
		var mod: Dictionary = sim.defs.modules[module_id]
		lines.append(mod.blurb)
		install_button.text = "Bolt on %s" % mod.name
		install_button.set_meta("module_id", module_id)
	bay_detail.text = "\n".join(lines)
	bay_detail.visible = not lines.is_empty()
	if reseat_button != null and is_instance_valid(reseat_button):
		reseat_button.visible = not sheared.is_empty()
		reseat_button.text = "Reseat sheared parts — %d scrip" % (4 * sheared.size())
		reseat_button.disabled = int(sim.player.get("scrip", 0)) < 4 * sheared.size()
	_refresh_fab()


func _refresh_fab() -> void:
	if Game.sim == null or not Game.sim.defs.has("harvest"):
		return
	for card in fab_cards:
		if not is_instance_valid(card):
			continue
		var recipe: Dictionary = card.recipe
		var recipe_id := str(recipe.id)
		var module_id := str(recipe.module)
		var mod: Dictionary = Game.sim.defs.modules[module_id]
		var afford := true
		var cost_bits: Array = []
		for id in recipe.cost.keys():
			var need := int(recipe.cost[id])
			var have := int(Game.sim.player.cargo.get(str(id), 0))
			cost_bits.append("%d/%d %s" % [have, need, Game.sim.resource_name(str(id))])
			if have < need:
				afford = false
		var bolted: bool = bool(Game.sim.player.modules.has(module_id))
		var slot := str(mod.get("slot", "Utility"))
		var slot_free := Fit.free_slots(Game.sim.defs, Game.sim.player).find(slot) >= 0
		var hypo: Dictionary = Game.sim.player.duplicate()
		hypo.modules = Game.sim.player.modules.duplicate()
		if not bolted:
			hypo.modules.append(module_id)
		var power_ok := float(Fit.stats(Game.sim.defs, hypo).power_spare) >= -0.01
		var busy := _bay_busy() and not _job_is("module", recipe_id)
		var making := _job_is("module", recipe_id)
		var status := "Fabricate"
		if bolted:
			status = "Sheared" if module_id in Game.sim.player.get("sheared", []) else "Bolted"
		elif making:
			status = "Making  %d%%" % _job_percent()
		elif not slot_free:
			status = "No hardpoint"
		elif not power_ok:
			status = "Reactor short"
		elif busy:
			status = "Bay busy"
		card.action.text = status
		card.action.disabled = bolted or not afford or not slot_free or not power_ok or busy or making
		card.cost.text = "   ·   ".join(cost_bits)
		card.cost.visible = not bolted and not making
		if card.preview.visible:
			card.preview.refresh(Game.sim.player, module_id)
	_refresh_market()


func _refresh_market() -> void:
	var sim = Game.sim
	if sim == null or not sim.defs.has("harvest"):
		return
	var in_pocket := PocketRules.in_pocket(sim)
	if chandlery_note != null and is_instance_valid(chandlery_note):
		var where := "Keel is inside Hollow Latch." if in_pocket else "Bring the keel inside Hollow Latch. The chandlery will not buy in the dark."
		var moved := ""
		if not sim.market.is_empty():
			var quotes: Array = []
			for mat_id in sim.market.keys():
				quotes.append("%s %d" % [sim.resource_name(str(mat_id)), PlasmaHarvest.price_of(sim, str(mat_id))])
			moved = " Board: %s." % ", ".join(quotes)
		var ease := ""
		if in_pocket and not sim.market.is_empty():
			ease = " Quotes ease one point every 8s at the Latch."
		chandlery_note.text = "%s  Purse %d scrip. Rack %d free.%s%s" % [where, int(sim.player.get("scrip", 0)), PlasmaHarvest.hangar_free(sim), moved, ease]
	for button in sell_buttons:
		if not is_instance_valid(button):
			continue
		var mat_id := str(button.get_meta("mat_id"))
		var have := int(sim.player.cargo.get(mat_id, 0))
		var price := PlasmaHarvest.price_of(sim, mat_id)
		button.visible = have > 0
		button.text = "Sell %s ×%d  (+%d scrip)" % [sim.resource_name(mat_id), have, price * have]
		button.disabled = not in_pocket or have <= 0
	for button in refine_buttons:
		if not is_instance_valid(button):
			continue
		var recipe_id := str(button.get_meta("recipe_id"))
		var recipe := {}
		for row in sim.defs.harvest.get("synthetics", []):
			if str(row.id) == recipe_id:
				recipe = row
				break
		if recipe.is_empty():
			continue
		var making := _job_is("refine", recipe_id)
		var bits := _cost_bits(sim, recipe.cost)
		if making:
			button.text = "Pouring %s  %d%%" % [sim.resource_name(recipe_id), _job_percent()]
		else:
			button.text = "Pour %s  (%s)" % [sim.resource_name(recipe_id), ", ".join(bits)]
		button.disabled = making or _bay_busy() or not _can_pay(sim, recipe.cost)
	for button in craft_buttons:
		if not is_instance_valid(button):
			continue
		var craft_id := str(button.get_meta("recipe_id"))
		var recipe := {}
		for row in sim.defs.harvest.get("craft_recipes", []):
			if str(row.craft) == craft_id:
				recipe = row
				break
		if recipe.is_empty():
			continue
		var spec: Dictionary = sim.defs.craft.get(craft_id, {})
		var making := _job_is("craft", craft_id)
		var lost := not PlasmaHarvest.lost_craft(sim, craft_id).is_empty()
		var verb := "Rebuild" if lost else "Lay"
		if making:
			button.text = "Laying %s  %d%%" % [str(spec.get("name", craft_id)), _job_percent()]
		else:
			button.text = "%s %s  (%s)" % [verb, str(spec.get("name", craft_id)), ", ".join(_cost_bits(sim, recipe.cost))]
		var room := lost or PlasmaHarvest.hangar_free(sim) > 0
		button.disabled = making or _bay_busy() or not _can_pay(sim, recipe.cost) or not room


func _cost_bits(sim, cost: Dictionary) -> Array:
	var bits: Array = []
	for id in cost.keys():
		bits.append("%d/%d %s" % [int(sim.player.cargo.get(str(id), 0)), int(cost[id]), sim.resource_name(str(id))])
	return bits


func _can_pay(sim, cost: Dictionary) -> bool:
	for id in cost.keys():
		if int(sim.player.cargo.get(str(id), 0)) < int(cost[id]):
			return false
	return true


func _bay_busy() -> bool:
	return Game.sim != null and bool(Game.sim.works.get("active", false))


func _job_is(kind: String, id: String) -> bool:
	if Game.sim == null or not bool(Game.sim.works.get("active", false)):
		return false
	return str(Game.sim.works.get("kind", "")) == kind and str(Game.sim.works.get("id", "")) == id


func _job_percent() -> int:
	var seconds := maxf(float(Game.sim.works.get("seconds", 1.0)), 0.1)
	return int(clampf(float(Game.sim.works.get("progress", 0.0)) / seconds, 0.0, 1.0) * 100.0)


func _on_sell(mat_id: String) -> void:
	if Game.sim == null:
		return
	PlasmaHarvest.sell(Game.sim, mat_id)
	_refresh_bay_text()


func _on_refine(recipe_id: String) -> void:
	if Game.sim == null:
		return
	PlasmaHarvest.start_refine(Game.sim, recipe_id)
	_refresh_bay_text()


func _on_lay(craft_id: String) -> void:
	if Game.sim == null:
		return
	PlasmaHarvest.start_craft(Game.sim, craft_id)
	_refresh_bay_text()


func _on_fabricate(recipe_id: String) -> void:
	if Game.sim == null:
		return
	PlasmaHarvest.fabricate(Game.sim, recipe_id)
	_refresh_bay_text()


func _on_install() -> void:
	if install_button == null or not install_button.has_meta("module_id"):
		return
	Game.sim.install(str(install_button.get_meta("module_id")))
	_refresh_bay_text()


func _on_reseat() -> void:
	if Game.sim == null:
		return
	Game.sim.reseat()
	_refresh_bay_text()


func _build_hail() -> void:
	hail_box = PanelContainer.new()
	hail_box.visible = false
	hail_box.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(hail_box)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	hail_box.add_child(box)
	box.add_child(ThemeKit.label("Vellum Compact hail", 18, Color("8eb7ff")))
	hail_note = ThemeKit.label("", 14, Color("e7f7ff"))
	hail_note.custom_minimum_size = Vector2(420, 0)
	box.add_child(hail_note)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var submit := ThemeKit.button("Heave to  (4)")
	submit.pressed.connect(_answer.bind("submit"))
	row.add_child(submit)
	hail_pay = ThemeKit.button("Pay the fine  (5)")
	hail_pay.pressed.connect(_answer.bind("pay"))
	row.add_child(hail_pay)
	var refuse := ThemeKit.button("Refuse  (6)")
	refuse.pressed.connect(_answer.bind("refuse"))
	row.add_child(refuse)


func _answer(choice: String) -> void:
	if Game.sim == null:
		return
	Game.sim.answer_hail(choice)


func _refresh_hail() -> void:
	if hail_box == null or Game.sim == null:
		return
	var open := bool(Game.sim.hail_open) and bool(Game.sim.player.alive)
	hail_box.visible = open
	if not open:
		return
	var screen := get_viewport().get_visible_rect().size
	hail_box.size = Vector2(460, 156)
	hail_box.position = Vector2(screen.x - 476, 60)
	var fine := int(Game.sim.hail_fine())
	var purse := int(Game.sim.player.get("scrip", 0))
	hail_note.text = "Heave to, and the guns stay cold for six seconds. The fine is %d scrip and clears the slate. Refuse, and the cutters fire. Purse %d." % [fine, purse]
	if hail_pay != null:
		hail_pay.disabled = purse < fine
		hail_pay.text = "Pay %d scrip  (5)" % fine


func _build_hangar() -> void:
	for child in hangar_box.get_children():
		child.queue_free()
	hangar_rows = {}
	hangar_box.add_theme_constant_override("separation", 6)
	var sim = Game.sim
	if Wing.boats(sim).is_empty():
		hangar_box.add_child(ThemeKit.label("No armed boats aboard. The yard at Hollow Latch lays fighters, pickets, mauls and menders.", 13, Color("8ec4d4")))
	else:
		hangar_box.add_child(ThemeKit.label("Wing orders hold until you change them. A boat that runs short rearms and goes back out.", 13, Color("8ec4d4")))
		var orders := GridContainer.new()
		orders.columns = 3
		orders.add_theme_constant_override("h_separation", 5)
		orders.add_theme_constant_override("v_separation", 5)
		for row in CommandStrip.ORDERS:
			var button := ThemeKit.button("%s  [%s]" % [row[0], row[2]])
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.add_theme_font_size_override("font_size", 13)
			button.custom_minimum_size.y = 32
			button.pressed.connect(_order.bind("wing", str(row[1])))
			orders.add_child(button)
		hangar_box.add_child(orders)
	for item in sim.craft:
		var card := BoatCard.new(item, str(sim.defs.craft[item.def_id].job))
		card.action.pressed.connect(_order.bind("boat", str(item.uid)))
		hangar_box.add_child(card)
		hangar_rows[str(item.uid)] = card
	_refresh_hangar()


func _refresh_hangar() -> void:
	var sim = Game.sim
	for item in sim.craft:
		var card: BoatCard = hangar_rows.get(item.uid)
		if card != null:
			card.read(sim, item)


func _fill_dossier() -> void:
	for child in dossier_box.get_children():
		child.queue_free()
	var sim = Game.sim
	var order := ["orbit", "atmosphere", "surface", "crust", "biosign", "ruins", "legal"]
	for body in sim.planets:
		var title := "%s    %d m" % [body.name, int(sim.player.pos.distance_to(body.pos))]
		var header := HBoxContainer.new()
		var planet := TextureRect.new()
		var portrait: Texture2D = SectorArt.texture(str(body.id))
		if portrait == null:
			portrait = SectorArt.texture(str(body.get("style", "cinder")))
		planet.texture = portrait
		planet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		planet.custom_minimum_size = Vector2(76, 76)
		header.add_child(planet)
		var heading := ThemeKit.label(title, 16)
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		header.add_child(heading)
		dossier_box.add_child(header)
		var dossier: Dictionary = sim.scans.get(body.id, {})
		var layers: Dictionary = dossier.get("layers", {})
		for key in order:
			var known := false
			var text := "sealed"
			if layers.has(key):
				known = bool(layers[key].known)
				text = str(layers[key].text) if known else "sealed"
			var col := Color("e7f7ff") if known else Color("4d6a78")
			dossier_box.add_child(ThemeKit.label("%s — %s" % [key, text], 13, col))
		if bool(dossier.get("complete", false)):
			var left := int(sim.deposits.get(body.id, 0))
			var legal := str(body.legal)
			dossier_box.add_child(ThemeKit.label("Seam: %s, %d crates. Title: %s." % [body.resource.name, left, legal], 14, Color("d7e6c8")))
		else:
			dossier_box.add_child(ThemeKit.label("Probe has not sealed this world.", 13, Color("8d826c")))
		dossier_box.add_child(ThemeKit.label(" ", 8))


func _heat_text() -> String:
	var sim = Game.sim
	var blocks: Array = []
	for row in HeatWords.lines(sim, sim.defs):
		var mem: Array = row.memory
		var memory := "Memory clear." if mem.is_empty() else "Memory: " + ", ".join(mem)
		var pace := "This lane holds the slate."
		if float(row.get("cool", 0.0)) > 0.01 and float(row.heat) > 0.5:
			pace = "Cooling %.0f a second. Clean in %.0fs." % [float(row.cool), float(row.until)]
		elif float(row.get("cool", 0.0)) > 0.01:
			pace = "Cooling %.0f a second out here." % float(row.cool)
		blocks.append("%s  (%s, %s)\nHeat %.0f — %s\n%s\n%s\n%s" % [
			row.name, row.kind, row.temper, row.heat, row.word, pace, row.blurb, memory
		])
	blocks.append("Inside Hollow Latch, a pardon costs 3 scrip for each point of heat. Memory stays on the slate.")
	blocks.append("Rule layers share one slate for a human agent or an NPC. Controller is a field, not a second health bar.")
	return "\n\n".join(blocks)


func _pardon(faction_id: String) -> void:
	if Game.sim == null:
		return
	Game.sim.say(HeatWords.pardon(Game.sim, faction_id))
	panel_body.text = _heat_text()


func _refresh_contract() -> void:
	if contract_note == null or Game.sim == null:
		return
	var sim = Game.sim
	var job: Dictionary = Contracts.offer(sim)
	var open := str(sim.contract.get("state", "")) == "open"
	var here := PocketRules.in_pocket(sim)
	var ready := Contracts.ready(sim)
	var where := "You are inside Hollow Latch." if here else "Fly into Hollow Latch to take this contract or turn it in."
	if open and not ready:
		where = "The contract is still open. %s" % where
	elif open and ready and not here:
		where = "The contract is finished. Turn it in inside Hollow Latch."
	elif open and ready:
		where = "The contract is finished. Turn it in here."
	var pay_line := ""
	if str(job.get("kind", "")) != "haul_ore":
		pay_line = "\nPays %d scrip." % int(job.get("pay", 0))
	contract_note.text = "%s\n%s%s\n%s" % [
		str(job.get("text", "The board is quiet.")),
		Contracts.progress_line(sim),
		pay_line,
		where,
	]
	var need := maxi(1, int(job.get("need", 1)))
	var have := int(job.get("progress", 0))
	if str(job.get("kind", "")) == "haul_ore":
		have = int(sim.player.cargo.get(str(job.get("material", "")), 0))
	contract_bar.max_value = need
	contract_bar.value = clampi(have, 0, need)
	contract_accept.text = "Take the contract"
	contract_turn.text = "Turn it in for %d scrip" % int(job.get("pay", 0))
	contract_accept.disabled = open or not here
	contract_turn.disabled = not open or not here or not ready
	contract_leave.disabled = not open


func _contract(action: String) -> void:
	if Game.sim == null:
		return
	match action:
		"accept":
			Contracts.accept(Game.sim)
		"turn":
			Contracts.turn_in(Game.sim)
		"leave":
			Contracts.abandon(Game.sim)
	panel_body.text = _quest_text()
	_refresh_contract()


func _quest_text() -> String:
	var blocks: Array = []
	var kept := QuestLog.purse(Game.sim)
	if kept > 0:
		blocks.append("Kept from finished charters and contracts: %d scrip." % kept)
	for entry in QuestLog.entries(Game.sim.defs, Game.sim):
		var objective := str(entry.get("objective", ""))
		var next_line := "\nNow: %s" % objective if objective != "" else ""
		var count := int(entry.get("steps", 0))
		var progress := ""
		if count > 0 and str(entry.state) != "done":
			progress = "  step %d/%d" % [int(entry.get("step", 0)) + 1, count]
		var payoff := str(entry.get("payoff", ""))
		var pay_line := "\nPays: %s" % payoff if payoff != "" and str(entry.state) != "done" else ""
		blocks.append("%s  [%s / %s]%s\n%s%s%s" % [entry.title, entry.kind, entry.state, progress, entry.summary, next_line, pay_line])
	if blocks.is_empty():
		return "The log is blank."
	return "\n\n".join(blocks)


func _build_claim_box(parent: Node) -> void:
	claim_box = VBoxContainer.new()
	claim_box.visible = false
	claim_box.add_theme_constant_override("separation", 6)
	parent.add_child(claim_box)
	claim_board = ThemeKit.label("", 13, Color("d7e6c8"))
	claim_box.add_child(claim_board)
	claim_status = ThemeKit.label("", 14)
	var sections := {
		"print_core": "Stake",
		"sow": "Cinder-heat",
		"sow_shade": "Ash-shade",
		"sow_kiln": "Kiln-glass",
		"sow_rime": "Rime-cold",
		"ward": "Defense and vault",
	}
	for spec in [
		["print_core", "Print a Claim Core", "claim_core"],
		["plant", "Plant the core", "claim_core"],
		["dome", "Raise the ash dome", "dome"],
		["sow", "Sow ember kale", "ember_kale"],
		["harvest", "Take the kale aboard", "ember_kale"],
		["stock", "Stock an ash hen", "ash_hen"],
		["feed", "Feed the hen", "ash_hen"],
		["sow_shade", "Sow lamp lichen", "lamp_lichen"],
		["harvest_shade", "Take the lichen aboard", "lamp_lichen"],
		["stock_moth", "Stock a lamp moth", "lamp_moth"],
		["feed_moth", "Feed the moth", "lamp_moth"],
		["sow_kiln", "Sow glasswheat", "glasswheat"],
		["harvest_kiln", "Take the wheat aboard", "glasswheat"],
		["stock_newt", "Stock a cinder newt", "cinder_newt"],
		["feed_newt", "Feed the newt", "cinder_newt"],
		["sow_rime", "Sow rime reed", "rime_reed"],
		["harvest_rime", "Take the reed aboard", "rime_reed"],
		["stock_hare", "Stock a rime hare", "rime_hare"],
		["feed_hare", "Feed the hare", "rime_hare"],
		["ward", "Light a lamp ward", "ash_lamp"],
		["turret", "Stake a turret", "sentinel"],
		["patch", "Patch the core", "claim_core"],
		["store_seed", "Vault a kale", "ember_kale"],
		["take_seed", "Take kale from the vault", "ember_kale"],
	]:
		if sections.has(str(spec[0])):
			claim_box.add_child(ThemeKit.label(str(sections[str(spec[0])]), 15, Color("5ad7f0")))
		var button := _goods_button(spec[1], spec[2])
		button.pressed.connect(_claim_act.bind(str(spec[0])))
		claim_box.add_child(button)
		claim_buttons[str(spec[0])] = button
	claim_box.add_child(claim_status)


func _refresh_claim() -> void:
	if claim_status == null or Game.sim == null:
		return
	if claim_board != null:
		claim_board.text = PocketRules.board(Game.sim)
	claim_status.text = PocketRules.describe(Game.sim)
	var gates: Dictionary = PocketRules.availability(Game.sim)
	for action in claim_buttons.keys():
		var button: Button = claim_buttons[action]
		button.disabled = not bool(gates.get(action, false))


func _claim_act(action: String) -> void:
	if Game.sim == null:
		return
	PocketRules.act(Game.sim, action)
	_refresh_claim()


func reset_overlays() -> void:
	results.hide()
	finish_at = -1
	for button in campaign_actions:
		button.visible = not Game.duel
	_fit()
	_close_panel()
	if options_box != null:
		options_box.hide()
		_paint_views()
	if pause_box != null:
		pause_box.hide()
	if dead_box != null:
		dead_box.hide()
	dossier_timer = 0.0


func _recall_uid(uid: String) -> void:
	if Game.sim == null:
		return
	CraftOrders.recall(Game.sim, uid)


func _launch(def_id: String) -> void:
	if def_id == "" or Game.sim == null:
		return
	var message := CraftOrders.launch(Game.sim, def_id)
	if message != "":
		Game.sim.say(message)


func _boat_id() -> String:
	if Game.sim == null:
		return ""
	for def_id in ["fighter", "salvage_tender", "away_shuttle"]:
		for item in Game.sim.craft:
			if str(item.def_id) == def_id:
				return def_id
	return ""


func _save() -> void:
	var message := Game.write_save()
	if Game.sim != null and message != "Log written.":
		Game.sim.say(message)


func _load() -> void:
	var message := Game.try_load()
	if message != "":
		if Game.sim != null:
			Game.sim.say(message)
		return
	Game.mode = "sector"
	Game.paused = false
	reset_overlays()
	pause_box.hide()
	if Game.sim.player.alive:
		dead_box.hide()
	_close_panel()
	var world := get_parent().get_node_or_null("Sector")
	if world != null and world.has_method("snap"):
		world.snap()


func _menu() -> void:
	Game.abandon()
	var main := get_parent()
	if main.has_method("show_menu"):
		main.show_menu()


class BoatCard extends PanelContainer:
	var action := ThemeKit.button("Launch")
	var state := ThemeKit.label("", 12, Silhouette.CYAN)
	var gauges := Control.new()
	var hull := 1.0
	var charge := 1.0

	func _init(item: Dictionary, job: String) -> void:
		var shell := ThemeKit.card(Color("2b5367"))
		shell.bg_color = Color("081725")
		shell.set_content_margin_all(8)
		add_theme_stylebox_override("panel", shell)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		add_child(row)
		var art := TextureRect.new()
		art.texture = Silhouette.texture(str(item.def_id))
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size = Vector2(72, 44)
		row.add_child(art)
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 2)
		row.add_child(column)
		var head := HBoxContainer.new()
		column.add_child(head)
		var title := ThemeKit.label(str(item.name), 15)
		title.autowrap_mode = TextServer.AUTOWRAP_OFF
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		state.autowrap_mode = TextServer.AUTOWRAP_OFF
		state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(state)
		gauges.custom_minimum_size = Vector2(0, 7)
		gauges.draw.connect(_meters)
		column.add_child(gauges)
		column.add_child(ThemeKit.label(job, 12, Silhouette.STEEL))
		action.custom_minimum_size = Vector2(78, 34)
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		action.size_flags_horizontal = Control.SIZE_SHRINK_END
		action.add_theme_font_size_override("font_size", 13)
		row.add_child(action)

	func read(sim, item: Dictionary) -> void:
		var word := CommandStrip.state_word(sim, item)
		if state.text != word:
			state.text = word
		action.text = "Launch" if str(item.state) in ["docked", "lost"] else "Recall"
		action.disabled = str(item.state) == "lost" or float(item.get("rearm", 0.0)) > 0.0
		hull = float(item.hp) / maxf(1.0, float(item.max_hp))
		charge = float(item.battery) / maxf(1.0, float(item.max_battery))
		gauges.queue_redraw()

	func _meters() -> void:
		var half := gauges.size.x * 0.5 - 3.0
		for i in 2:
			var box := Rect2(i * (half + 6.0), 1, half, 4)
			gauges.draw_rect(box, Color("183447"))
			box.size.x *= clampf(hull if i == 0 else charge, 0, 1)
			gauges.draw_rect(box, Silhouette.CYAN if i == 0 else Silhouette.AMBER)


class ModuleCard extends PanelContainer:
	var recipe: Dictionary
	var action := ThemeKit.button("Fabricate")
	var cost := ThemeKit.label("", 13, Silhouette.STEEL)
	var preview := BayPreview.new()

	func _init(row: Dictionary, scroll: ScrollContainer) -> void:
		recipe = row
		var mod: Dictionary = Game.sim.defs.modules[row.module]
		var shell := ThemeKit.card(Color("2b5367"))
		shell.bg_color = Color("081725")
		add_theme_stylebox_override("panel", shell)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		add_child(column)
		var heading := HBoxContainer.new()
		heading.add_theme_constant_override("separation", 12)
		column.add_child(heading)
		var detail := Control.new()
		detail.custom_minimum_size = Vector2(124, 60)
		detail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		detail.draw.connect(_component.bind(detail, mod))
		heading.add_child(detail)
		var legend := VBoxContainer.new()
		legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		legend.add_theme_constant_override("separation", 1)
		heading.add_child(legend)
		legend.add_child(ThemeKit.label(mod.name, 16))
		var effects: Dictionary = mod.effects
		var gains: Array = []
		var names := {"hp": "hull", "cargo": "cargo", "sensor": "sensor", "gun_damage": "damage", "thrust": "thrust", "strafe": "strafe", "screen": "screen"}
		for key in names:
			if effects.has(key):
				gains.append("+%d %s" % [effects[key], names[key]])
		if effects.has("rearm"):
			gains.append("-%d%% rearm time" % int(100.0 * effects.rearm))
		legend.add_child(ThemeKit.label("   ".join(gains), 14, Silhouette.CYAN))
		legend.add_child(ThemeKit.label("%s   ·   +%d mass   ·   %d draw" % [mod.slot, effects.mass, effects.power_draw], 13, Silhouette.STEEL))
		column.add_child(cost)
		var controls := HBoxContainer.new()
		column.add_child(controls)
		var inspect := ThemeKit.button("Preview fit")
		inspect.toggle_mode = true
		inspect.toggled.connect(func(on: bool) -> void:
			inspect.text = "Hide fit" if on else "Preview fit"
			preview.visible = on
			if on:
				preview.refresh(Game.sim.player, str(row.module))
				# Let the container finish expanding before revealing the whole plan.
				await get_tree().process_frame
				if preview.is_visible_in_tree():
					scroll.ensure_control_visible(preview)
		)
		controls.add_child(inspect)
		controls.add_child(action)
		preview.hide()
		column.add_child(preview)

	func _component(tile: Control, mod: Dictionary) -> void:
		Silhouette.drafting_grid(tile, Rect2(Vector2.ZERO, tile.size), 16)
		# Internal utilities have no deck meshes. Show a detail of the corresponding
		# armor, cargo or sensor assembly, never add a fictitious external fitting.
		var art := Silhouette.fitting_id(Game.sim.player.class_id, mod.shape)
		var crop := Rect2(0, 0, 1, 1)
		match str(mod.id):
			"bond_plate":
				art = "plate"
				crop = Rect2(0.23, 0, 0.54, 0.31)
			"hold_net":
				art = "blister"
				crop = Rect2(0, 0, 1, 0.18)
			"signal_vane":
				art = "mast"
				crop = Rect2(0.28, 0, 0.38, 1)
			"ion_booster":
				crop.size.y = 0.31
			"screen_projector":
				art = "coil"
				crop = Rect2(0, 0, 0.42, 1)
			"ready_rack":
				art = "blister"
				crop = Rect2(0, 0.3, 1, 0.24)
			"plate_belt", "composite_belt":
				crop.size.y = 0.4 if art == mod.shape else 0.27
		var image := Silhouette.texture(art)
		var src := Rect2(crop.position * image.get_size(), crop.size * image.get_size())
		var room := tile.size - Vector2(10, 10)
		var dimensions := src.size * minf(room.x / src.size.x, room.y / src.size.y)
		var target := Rect2((tile.size - dimensions) * 0.5, dimensions)
		tile.draw_texture_rect_region(image, Rect2(target.position + Vector2(0, 3), dimensions), src, Color("010713b0"))
		tile.draw_texture_rect_region(image, target, src)


class BayPreview extends Control:
	var hull := ""
	var modules: Array = []
	var shapes: Array = []
	var health := 1.0
	var candidate := ""
	var sheared: Array = []
	var display_shapes: Array = []
	var highlight := ""
	var caption := ""
	var status := ""
	var stats: Array = []

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func refresh(ship: Dictionary, module_id: String) -> void:
		if hull != ship.class_id or modules != ship.modules or candidate != module_id or sheared != ship.get("sheared", []):
			hull = ship.class_id
			modules = ship.modules.duplicate()
			candidate = module_id
			sheared = ship.get("sheared", []).duplicate()
			shapes = Silhouette.shapes_of(Game.sim.defs, modules)
			_compare(ship)
			queue_redraw()
		var ratio := float(ship.hp) / maxf(float(ship.max_hp), 1.0)
		if ratio != health:
			health = ratio
			queue_redraw()

	func _compare(ship: Dictionary) -> void:
		var defs: Dictionary = Game.sim.defs
		var mod: Dictionary = defs.modules.get(candidate, {})
		highlight = str(mod.get("shape", ""))
		caption = str(mod.get("name", defs.ships[hull].callsign))
		status = "CURRENT FIT"
		var before := Fit.stats(defs, ship)
		var after := before
		display_shapes = shapes.duplicate()
		if not mod.is_empty() and candidate not in modules:
			status = "INTERNAL FIT" if highlight == "" else "PROPOSED FIT"
			var sample := ship.duplicate()
			sample.modules = modules + [candidate]
			if not Fit.free_slots(defs, ship).has(mod.slot):
				# Compare to the stock keel when the part conflicts with a permanent fit.
				status = "STOCK SAMPLE"
				sample.modules = [candidate]
				before = Fit.stats(defs, {"class_id": hull})
			after = Fit.stats(defs, sample)
			display_shapes = Silhouette.shapes_of(defs, sample.modules)
		elif candidate in sheared:
			status = "SHEARED"
		var plan := Silhouette.bounds(hull, display_shapes)
		# Reserve room for the yard part's blurb and bolt action above the helm.
		var max_height := 162 if candidate in ship.get("yard", []) else 188
		custom_minimum_size.y = clampf(340.0 / plan.size.aspect(), 96, max_height) + 130
		stats = [
			["OVER MASS" if after.keel_warn else "MASS", before.mass, after.mass],
			["YAW  °/S", before.yaw_deg, after.yaw_deg],
			["SPARE POWER", before.power_spare, after.power_spare],
			["CARGO", before.cargo_cap, after.cargo_cap],
			["SENSOR", before.sensor, after.sensor],
			["SIGNATURE", before.signature_word, after.signature_word],
		]
		if mod.get("effects", {}).has("gun_damage"):
			stats[3] = ["DAMAGE", before.gun.damage, after.gun.damage]
		elif mod.get("effects", {}).has("hp"):
			stats[3] = ["HULL", before.hp_max, after.hp_max]
		elif mod.get("effects", {}).has("screen"):
			stats[3] = ["SCREEN", before.screen, after.screen]
		elif mod.get("effects", {}).has("thrust"):
			stats[3] = ["THRUST", before.thrust, after.thrust]
			stats[4] = ["STRAFE ACCEL", before.strafe_accel, after.strafe_accel]

	func _draw() -> void:
		if hull == "":
			return
		var font := get_theme_font("font", "Label")
		var board := Rect2(1, 1, size.x - 2, size.y - 95)
		Silhouette.drafting_grid(self, board, 20)
		draw_string(font, Vector2(12, 23), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
		var accent := Silhouette.CYAN if status == "CURRENT FIT" else Silhouette.AMBER
		draw_string(font, Vector2(0, 22), status, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 12, 12, accent)
		var area := board.grow_individual(-8, -30, -8, -6)
		Silhouette.preview(self, hull, display_shapes, health, Vector2.ZERO, area, highlight)
		var cell := size.x / 3.0
		for i in stats.size():
			var row: Array = stats[i]
			var p := Vector2(cell * (i % 3), board.end.y + 2 + 46 * floori(i / 3.0))
			draw_rect(Rect2(p, Vector2(cell - 1, 45)), Color("0d2435"))
			var label := str(row[0])
			var value := str(row[2]) if row[2] is String else "%.0f" % row[2]
			var old := str(row[1]) if row[1] is String else "%.0f" % row[1]
			var ink := Silhouette.AMBER if label == "OVER MASS" else Silhouette.STEEL
			draw_string(font, p + Vector2(0, 16), label, HORIZONTAL_ALIGNMENT_CENTER, cell, 12, ink)
			if old != value:
				value = old + " → " + value
			draw_string(font, p + Vector2(0, 36), value, HORIZONTAL_ALIGNMENT_CENTER, cell, 14,
				Silhouette.CYAN if row[1] != row[2] else Color.WHITE)
