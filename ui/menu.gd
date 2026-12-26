extends CanvasLayer

signal start_game(class_id: String)
signal preview_sound(kind: String)
signal start_duel
signal planetfall
signal trial(settings: Dictionary)
var lab: Control
signal start_gauntlet(class_id: String)
signal continue_game
signal enter_world(payload: Dictionary)
signal quit_game
signal chart_changed

var root_box: VBoxContainer
var mast: Label
var preview: HBoxContainer
var preview_label: Label
var preview_stats: Label
var select_box: Control
const Departure := preload("res://ui/departure.gd")
var dock := Departure.new()
var login_plate: Control
var ships_box: Control
var worlds_box: Control
var selected_class := "kestrel"
var selected_id := ""
var fly: Button
var commission: Button
var sign_out: Button
var world_back: Button
var register: Control
var chart: Control
var continue_button: Button
var full_button: Button
var galaxy_button := ThemeKit.button("Galaxy")
var survey_auto := false
var survey_controls := HBoxContainer.new()
var email_edit: LineEdit
var password_edit: LineEdit
var confirm_edit: LineEdit
var auth_status: Label
var ships_status: Label
var ships_list: VBoxContainer
var worlds_status: Label
var worlds_list: VBoxContainer
var chosen_ship := ""
var creating_ship := false
var waiting := ""
var select_row: GridContainer
var select_scroll: ScrollContainer
var select_spacer: Control
var creating_account := false
var sign_in_button: Button
var create_button: Button
var login_back: Button

var backdrop: Control
var root: Control
const Yard := preload("res://ui/berth_world.gd")
var stage_host: SubViewportContainer
var stage_view: SubViewport
var stage: Node3D


func _ready() -> void:
	layer = 30
	stage_host = SubViewportContainer.new()
	stage_host.stretch = true
	stage_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage_host)
	stage_view = SubViewport.new()
	stage_view.own_world_3d = true
	stage_view.msaa_3d = Viewport.MSAA_2X
	stage_view.transparent_bg = false
	stage_view.handle_input_locally = false
	stage_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage_view.size = Vector2i(1280, 720)
	stage_host.add_child(stage_view)
	stage = Yard.new()
	stage_view.add_child(stage)
	backdrop = Backdrop.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	root = Control.new()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = ThemeKit.build()
	add_child(root)
	root.add_child(dock)
	root_box = VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 10)
	root.add_child(root_box)
	mast = ThemeKit.heading("DARK\nSECTOR", 78)
	mast.add_theme_constant_override("line_spacing", -18)
	mast.add_theme_color_override("font_shadow_color", Color("0b1d35"))
	mast.add_theme_constant_override("shadow_offset_y", 4)
	root_box.add_child(mast)
	var space := Control.new()
	space.custom_minimum_size.y = 14
	space.draw.connect(func():
		var mid := space.size.y * .5
		var edge := space.size.x
		space.draw_line(Vector2(0, mid), Vector2(edge, mid), Color("5283a1"), 1.)
		space.draw_line(Vector2(0, mid), Vector2(edge * .23, mid), Color("70e4fa"), 3.)
		for i in 4:
			var at := Vector2(edge - 3 - 8 * i, mid)
			space.draw_line(at + Vector2(-2, 4), at + Vector2(2, -4), Color("88daec"), 2., true)
	)
	root_box.add_child(space)
	var enter := ThemeKit.primary("Enter the Reach")
	enter.pressed.connect(_enter_reach)
	_navigation(enter, "launch")
	continue_button = ThemeKit.button("Continue log")
	continue_button.visible = false
	continue_button.pressed.connect(func(): continue_game.emit())
	_navigation(continue_button, "log")
	var surface := ThemeKit.button("Planetfall")
	surface.tooltip_text = "Free exploration on foot. Practice without changing your campaign."
	surface.pressed.connect(func(): planetfall.emit())
	_navigation(surface, "planet")
	var duel := ThemeKit.button("Quick duel")
	duel.pressed.connect(func(): start_duel.emit())
	_navigation(duel, "duel")
	var proving := ThemeKit.button("Proving range")
	proving.pressed.connect(open_lab)
	_navigation(proving, "range")
	var gauntlet := ThemeKit.button("Gauntlet")
	gauntlet.tooltip_text = "Five Red Keel waves with a full wing. Flies the keel shown on the right."
	gauntlet.pressed.connect(func(): start_gauntlet.emit(stage.featured))
	_navigation(gauntlet, "wing")
	var fleet := ThemeKit.button("Fleet register")
	fleet.pressed.connect(_show_register)
	_navigation(fleet, "fleet")
	var chart_button := ThemeKit.button("Reach chart")
	chart_button.pressed.connect(_show_chart)
	_navigation(chart_button, "chart")
	if not OS.has_feature("web"):
		var quit := ThemeKit.button("Leave")
		quit.pressed.connect(func(): quit_game.emit())
		_navigation(quit, "exit")
	_build_preview()
	full_button = ThemeKit.button("Full screen")
	full_button.pressed.connect(_toggle_fullscreen)
	root.add_child(full_button)
	root.add_child(galaxy_button)
	galaxy_button.pressed.connect(_toggle_galaxy)
	survey_controls.hide()
	root.add_child(survey_controls)
	for direction in [-1,1]:
		var key := ThemeKit.button("Zoom out" if direction<0 else "Zoom in")
		key.pressed.connect(_survey_zoom.bind(direction))
		survey_controls.add_child(key)
	select_box = VBoxContainer.new()
	select_box.add_theme_constant_override("separation", 8)
	select_box.visible = false
	root.add_child(select_box)
	var commission_kicker := ThemeKit.label("COMMISSION", 13, Color("5ad7f0"))
	commission_kicker.custom_minimum_size.x = 320.0
	select_box.add_child(commission_kicker)
	var commission_title := ThemeKit.heading("Choose a mothership", 25)
	commission_title.custom_minimum_size.x = 320.0
	select_box.add_child(commission_title)
	var commission_copy := ThemeKit.label("Needle scouts, Barn hauls, Beak fights. The yard fit comes with the keel.", 14, Color("b7d7e2"))
	commission_copy.custom_minimum_size.x = 320.0
	select_box.add_child(commission_copy)
	select_spacer = Control.new()
	select_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	select_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	select_box.add_child(select_spacer)
	select_scroll = ScrollContainer.new()
	select_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	select_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	select_scroll.follow_focus = true
	select_box.add_child(select_scroll)
	select_row = GridContainer.new()
	select_row.columns = 3
	select_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	select_row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	select_row.add_theme_constant_override("h_separation", 12)
	select_row.add_theme_constant_override("v_separation", 12)
	select_scroll.add_child(select_row)
	for class_id in ["vesper", "anvil", "kestrel"]:
		select_row.add_child(_card(class_id))
	var back := ThemeKit.button("Back")
	back.pressed.connect(func(): _show_ships() if creating_ship else _show_root())
	select_box.add_child(back)
	select_box.gui_input.connect(_select_surface_input)
	_build_login()
	_build_ships()
	_build_worlds()
	Online.finished.connect(_on_online)
	register = preload("res://ui/fleet_register.gd").new()
	register.closed.connect(_show_root)
	register.guide_requested.connect(_show_guide)
	root.add_child(register)
	chart = preload("res://ui/reach_chart.gd").new()
	chart.closed.connect(_show_root)
	chart.changed.connect(func(): chart_changed.emit())
	chart.hide()
	root.add_child(chart)
	# Wrapped labels report a one-character-wide minimum until the first layout.
	for box in [root_box, select_box, register]:
		box.minimum_size_changed.connect(_fit, CONNECT_DEFERRED)
	_show_root()
	get_viewport().size_changed.connect(_fit)
	call_deferred("_fit")


func _process(_delta: float) -> void:
	if not login_plate.is_visible_in_tree():
		return
	var focus := get_viewport().gui_get_focus_owner()
	var field := focus as LineEdit if focus in [email_edit,password_edit,confirm_edit] else null
	var bounds := ScreenKit.keyboard_bounds(dock.size.y) if field != null else Vector2(0,dock.size.y)
	dock.avoid_keyboard(field,bounds)
	full_button.visible = not dock.keyboard_open


func _fit() -> void:
	var screen := get_viewport().get_visible_rect().size
	if screen.x < 64.0:
		screen = Vector2(1280, 720)
	stage_host.position = Vector2.ZERO
	stage_host.size = screen
	backdrop.position = Vector2.ZERO
	backdrop.size = screen
	root.position = Vector2.ZERO
	root.size = screen
	_touch_menu()
	var touch := ScreenKit.wants_touch()
	var portrait := screen.aspect() < 1.15
	stage_host.stretch_shrink = 2 if touch and screen.y > 1300 else 1
	var mark_y := 18.0
	var compact := touch and not portrait and ScreenKit.view_per_window() > 1.25
	var menu_w := screen.x * .86 if portrait else 374.0
	if compact:
		menu_w = minf(screen.x * .36, 249. * ScreenKit.view_per_window())
	mast.text = "DARK SECTOR" if portrait or compact else "DARK\nSECTOR"
	mast.add_theme_font_size_override("font_size", int(menu_w * (.116 if portrait or compact else .201)))
	mast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if portrait else HORIZONTAL_ALIGNMENT_LEFT
	var menu_h := root_box.get_combined_minimum_size().y
	var fit := minf(1., screen.y * .95 / maxf(menu_h, 1.))
	root_box.scale = Vector2.ONE * fit
	root_box.position = Vector2(screen.x * .07, screen.y * .92 - menu_h * fit if portrait else (screen.y - menu_h * fit) * .5)
	root_box.size = Vector2(menu_w, menu_h)
	backdrop.show_region = root_box.position.y > 61. * minf(2.5, ScreenKit.view_per_window())
	var scale := _slot_scale()
	preview_stats.visible = (root_box.position.y > screen.y * .43 if portrait else screen.y > 550.)
	preview.size = Vector2(minf(screen.x * .91, 434 * scale), (72 if preview_stats.visible else 48) * scale)
	preview.position = Vector2((screen.x - preview.size.x) * .5, root_box.position.y - preview.size.y - 32) if portrait else screen - preview.size - Vector2(44, 36)
	select_box.position = Vector2(28, 18)
	select_box.size = screen - Vector2(56, 32)
	if select_row != null:
		var stacked := touch or screen.x < 980.0
		select_row.columns = 1 if stacked else 3
		if select_spacer != null:
			select_spacer.visible = true
			select_spacer.custom_minimum_size = Vector2(0, 150 if stacked else 0)
		if select_scroll != null:
			select_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL if stacked else Control.SIZE_SHRINK_END
			select_scroll.custom_minimum_size = Vector2(0, 0 if stacked else select_row.get_combined_minimum_size().y)
	if dock.visible:
		dock.fit(screen)
	var register_scale := minf(screen.x / 750.0, ScreenKit.view_per_window()) if portrait else 1.0
	register.position = Vector2(36, 36)
	register.scale = Vector2.ONE * register_scale
	register.size = (screen - Vector2(72, 72)) / register_scale
	chart.position = Vector2(28, 18)
	chart.size = screen - Vector2(56, 36)
	if full_button != null:
		var finger := ScreenKit.finger() if ScreenKit.wants_touch() else 40.0
		full_button.size = Vector2(maxf(180.0, finger * 2.6), maxf(40.0, finger * 0.72))
		full_button.position = Vector2(screen.x - full_button.size.x - 16.0, 16.0)
		full_button.text = ScreenKit.fullscreen_label()
		galaxy_button.size = Vector2(full_button.size.x*.86,full_button.size.y)
		galaxy_button.position = full_button.position - Vector2(galaxy_button.size.x+8.,0.)
		galaxy_button.add_theme_font_size_override("font_size",roundi(maxf(16.,finger*.28)))
		for button in survey_controls.get_children():
			button.custom_minimum_size = galaxy_button.size
			button.add_theme_font_size_override("font_size",roundi(maxf(16.,finger*.28)))
		survey_controls.position = Vector2(16.,screen.y-full_button.size.y-16.)
		if ScreenKit.wants_touch():
			full_button.add_theme_font_size_override("font_size", int(finger * 0.28))
		if touch:
			mark_y = full_button.position.y + full_button.size.y + 10.0
			if portrait:
				select_box.position.y = mark_y
				select_box.size.y = screen.y - mark_y - 14
	backdrop.queue_redraw()


func _touch_menu() -> void:
	if not ScreenKit.wants_touch():
		# Restore the title controls when a browser widens past the touch breakpoint.
		for button in root_box.get_children():
			if button is Button and button.has_meta("base_font"):
				var primary: bool = button.get_meta("base_font") == 22
				button.custom_minimum_size.y = 58 if primary else 48
				button.add_theme_font_size_override("font_size", int(button.get_meta("base_font")))
				for state in ["normal", "hover", "pressed"]:
					var plate: StyleBox = button.get_theme_stylebox(state)
					var inset := 70. if primary else 62.
					if plate.content_margin_left != inset:
						plate.content_margin_left = inset
		for label in [preview_label, preview_stats]:
			if label.has_meta("base_font"):
				label.add_theme_font_size_override("font_size", int(label.get_meta("base_font")))
		return
	var finger := ScreenKit.finger()
	for box in [root_box, preview, select_box]:
		if box == null:
			continue
		_touch_branch(box, finger)


func _touch_branch(node: Node, finger: float) -> void:
	if node == mast:
		return
	if node is Button:
		var button := node as Button
		button.custom_minimum_size = Vector2(button.custom_minimum_size.x, finger * 0.78)
		if not button.has_meta("base_font"):
			button.set_meta("base_font", button.get_theme_font_size("font_size"))
		if button.get_parent() == root_box:
			for state in ["normal", "hover", "pressed"]:
				var plate := button.get_theme_stylebox(state)
				var inset := roundf(finger * 1.04)
				if plate.content_margin_left != inset:
					plate.content_margin_left = inset
		var button_font := int(button.get_meta("base_font"))
		button.add_theme_font_size_override("font_size", maxi(int(round(button_font * ScreenKit.view_per_window())), int(finger * 0.26)))
	elif node is Label:
		var label := node as Label
		if not label.has_meta("base_font"):
			label.set_meta("base_font", label.get_theme_font_size("font_size"))
		var base_font := int(label.get_meta("base_font"))
		label.add_theme_font_size_override("font_size", maxi(int(round(base_font * ScreenKit.view_per_window())), int(finger * 0.28)))
	elif node is LineEdit:
		var field := node as LineEdit
		field.custom_minimum_size = Vector2(0, finger * 0.78)
		field.add_theme_font_size_override("font_size", int(finger * 0.28))
	for child in node.get_children():
		_touch_branch(child, finger)


func _toggle_fullscreen() -> void:
	ScreenKit.toggle_fullscreen()
	if full_button != null:
		full_button.text = ScreenKit.fullscreen_label()


func show_root() -> void:
	_show_root()
	show()


func show_worlds() -> void:
	_show_worlds()
	show()


func _toggle_galaxy() -> void:
	if stage.mode == "galaxy":
		_show_root()
		return
	_hide_pages()
	backdrop.hide()
	survey_controls.show()
	galaxy_button.text = "Back to menu"
	galaxy_button.show()
	survey_auto = true
	stage.set_mode("galaxy")


func _survey_zoom(direction: int) -> void:
	var start: float = stage.survey.zoom_now if survey_auto else stage.survey_zoom
	survey_auto = false
	stage.survey_zoom = clampf(start*pow(1.65,direction),Game.MIN_ZOOM,.9)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or stage.mode != "galaxy":
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		stage.survey.orbit(event.relative)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_survey_zoom(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_show_root()
	else:
		return
	get_viewport().set_input_as_handled()


func _hide_pages() -> void:
	full_button.show()
	galaxy_button.hide()
	survey_controls.hide()
	root_box.hide()
	preview.hide()
	dock.hide()
	select_box.hide()
	login_plate.hide()
	ships_box.hide()
	worlds_box.hide()
	register.hide()
	chart.hide()


func open_lab() -> void:
	_hide_pages()
	_stage_live(false)
	full_button.hide()
	lab = preload("res://ui/proving_range.gd").new()
	lab.back.connect(close_lab)
	lab.cue.connect(preview_sound.emit)
	lab.sortie.connect(func(settings):
		close_lab()
		trial.emit(settings)
	)
	root.add_child(lab)


func close_lab() -> void:
	lab.queue_free()
	lab = null
	full_button.show()
	_show_root()


func _show_root() -> void:
	_hide_pages()
	backdrop.show()
	galaxy_button.text = "Galaxy"
	galaxy_button.show()
	root_box.show()
	preview.show()
	backdrop.wash = "left"
	backdrop.queue_redraw()
	stage.set_mode("title")
	_stage_live(true)


func _show_select() -> void:
	_hide_pages()
	select_box.show()
	# Keep the commissioning surface interactive after a mobile layout pass.
	# The parent menu intentionally ignores input so the 3D stage can remain
	# visible, while this page and its scroll content must explicitly capture it.
	select_box.mouse_filter = Control.MOUSE_FILTER_STOP
	select_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.wash = "bottom"
	backdrop.queue_redraw()
	stage.set_mode("select")
	_stage_live(true)
	call_deferred("_fit")


func _select_surface_input(event: InputEvent) -> void:
	if not creating_ship:
		return
	var released := false
	var point := Vector2.ZERO
	if event is InputEventScreenTouch:
		released = not event.pressed
		point = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		released = not event.pressed
		point = event.position
	if not released:
		return
	for card in select_row.get_children():
		for candidate in card.find_children("*", "Button", true, false):
			var button := candidate as Button
			if button != null and button.visible and button.get_global_rect().has_point(select_box.get_global_transform() * point):
				_choose(button.get_meta("class_id", ""))
				return


func _enter_reach() -> void:
	if Online.signed_in():
		waiting = "/api/session"
		auth_status.text = "Checking the account…"
		Online.refresh_session()
		_show_login()
		return
	_show_login()


func _build_login() -> void:
	login_plate = dock.page()
	email_edit = _field("Email address", false)
	password_edit = _field("Password", true)
	confirm_edit = _field("Confirm password", true)
	email_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	dock.put(login_plate, email_edit, Rect2(0, 146, 480, 54), 22)
	dock.put(login_plate, password_edit, Rect2(0, 245, 480, 54), 22)
	dock.put(login_plate, confirm_edit, Rect2(0, 344, 480, 54), 22)
	auth_status = ThemeKit.label("", 16, Color("ffbe9c"))
	auth_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sign_in_button = ThemeKit.primary("Sign in")
	sign_in_button.pressed.connect(_submit_login)
	dock.put(login_plate, sign_in_button, Rect2(0, 383, 480, 61), 25)
	_primary_icon(sign_in_button)
	create_button = ThemeKit.button("Create account")
	create_button.pressed.connect(_begin_create)
	login_back = ThemeKit.button("Back")
	login_back.pressed.connect(_login_back)
	email_edit.text_submitted.connect(func(_text): password_edit.grab_focus())
	password_edit.text_submitted.connect(func(_text): confirm_edit.grab_focus() if creating_account else _submit_login())
	confirm_edit.text_submitted.connect(func(_text): _submit_register())
	_set_create_mode(false)


func _list(page: Control, frame: Rect2) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	dock.put(page, scroll, frame)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list


func _build_ships() -> void:
	ships_box = dock.page()
	ships_status = ThemeKit.label("", 18, Color("bad6e9"))
	ships_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ships_status.max_lines_visible = 1
	ships_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	ships_status.clip_text = true
	dock.put(ships_box, ships_status, Rect2(0, 99, 480, 34), 18)
	ships_list = _list(ships_box, Rect2(0, 141, 480, 252))
	fly = ThemeKit.primary("Fly")
	fly.clip_text = true
	fly.pressed.connect(func(): _pick_ship(selected_id))
	_primary_icon(fly)
	commission = ThemeKit.button("+   Commission ship")
	commission.pressed.connect(func():
		creating_ship = true
		_show_select()
	)

	sign_out = ThemeKit.button("Sign out")
	sign_out.pressed.connect(_sign_out)
	_ship_layout(0)


func _list_height(count: int) -> float:
	return maxf(0., mini(count, 3) * 86 - 6)


func _ship_layout(count: int) -> void:
	dock.put(ships_box, ships_list.get_parent(), Rect2(0, 141, 480, _list_height(count)))
	var y := 149 + mini(3, count)*86
	dock.put(ships_box, fly, Rect2(0, y, 480, 55), 24)
	if count > 0:
		y += 67
	dock.put(ships_box, commission, Rect2(0, y, 304, 50), 20)
	dock.put(ships_box, sign_out, Rect2(316, y, 164, 50), 20)


func _build_worlds() -> void:
	worlds_box = dock.page()
	worlds_list = _list(worlds_box, Rect2(0, 155, 480, 252))
	worlds_status = ThemeKit.label("", 18, Color("ffbe9c"))
	world_back = ThemeKit.button("Back to motherships")
	world_back.pressed.connect(_show_ships)
	_world_layout(0)


func _world_layout(count: int) -> void:
	dock.put(worlds_box, worlds_list.get_parent(), Rect2(0, 155, 480, _list_height(count)))
	var y := 155 + mini(3, count)*86
	dock.put(worlds_box, worlds_status, Rect2(0, y, 480, 54), 18)
	dock.put(worlds_box, world_back, Rect2(0, y+58, 480, 53), 21)


func _primary_icon(button: Button) -> void:
	var icon := NavGlyph.new()
	icon.symbol = "depart"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _navigation(button: Button, icon: String) -> void:
	button.custom_minimum_size.y = 58 if icon == "launch" else 48
	button.add_theme_font_size_override("font_size", 22 if icon == "launch" else 19)
	var accent := Color("ffbb72") if icon == "duel" else (Color("cda2ff") if icon == "wing" else Color("7ce3ff"))
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state in ["normal", "hover", "pressed"]:
		var plate := button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		if plate == null:
			continue
		if icon != "launch":
			plate.bg_color = Color("071628ed").lerp(accent, .04 if state == "normal" else .24)
			plate.border_color = Color(accent, .52 if state == "normal" else 1.)
			plate.set_border_width_all(1)
			plate.border_width_left = 3
			plate.corner_radius_bottom_right = 12
		plate.content_margin_left = 70. if icon == "launch" else 62.
		button.add_theme_stylebox_override(state, plate)
	var glyph := NavGlyph.new()
	glyph.accent = accent
	glyph.symbol = icon
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(glyph)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_box.add_child(button)


func _build_preview() -> void:
	preview = HBoxContainer.new()
	preview.add_theme_constant_override("separation", 0)
	root.add_child(preview)
	var panel := PanelContainer.new()
	var glass := ThemeKit.glass()
	glass.set_content_margin_all(6)
	glass.border_width_top = 2
	glass.border_color = Color("56bacf")
	glass.bg_color = Color("071728ed")
	panel.add_theme_stylebox_override("panel", glass)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_label = ThemeKit.label("", 15, Color("c6edff"))
	preview_label.add_theme_font_override("font", ThemeKit.CONSOLE)
	preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preview_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 2)
	panel.add_child(stack)
	stack.add_child(preview_label)
	preview_stats = ThemeKit.label("", 14, Color("76daed"))
	preview_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_stats.add_theme_font_override("font", ThemeKit.CONSOLE)
	stack.add_child(preview_stats)
	for step in [-1, 1]:
		var arrow := ThemeKit.button("<" if step < 0 else ">")
		arrow.tooltip_text = "Previous mothership" if step < 0 else "Next mothership"
		arrow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		arrow.size_flags_vertical = Control.SIZE_EXPAND_FILL
		arrow.custom_minimum_size.x = 52 * _slot_scale()
		arrow.pressed.connect(_cycle_preview.bind(step))
		preview.add_child(arrow)
		if step == -1:
			preview.add_child(panel)
	_cycle_preview(0)


func _cycle_preview(step: int) -> void:
	var index := wrapi(Yard.HULLS.find(stage.featured) + step, 0, Yard.HULLS.size())
	var id: String = Yard.HULLS[index]
	var ship: Dictionary = Game.defs.ships[id]
	stage.feature(id)
	var stats := Fit.stats(Game.defs, {"class_id": id, "modules": []})
	preview_stats.text = "HULL  %d   /   YAW %.0f°/s   /   GUN %d" % [stats.hp_max, stats.yaw_deg, stats.gun.damage]
	preview_label.text = "%s   /   %s" % [str(ship.callsign).to_upper(), str(ship.class_name).to_upper()]


func _portrait(class_id: String, height: float) -> TextureRect:
	var art := TextureRect.new()
	art.texture = Silhouette.portrait(class_id)
	art.custom_minimum_size = Vector2(0, height)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art.clip_contents = true
	return art


func _field(hint: String, secret: bool) -> LineEdit:
	var node := LineEdit.new()
	node.placeholder_text = hint
	node.secret = secret
	if secret:
		node.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	var icon := Departure.FieldIcon.new()
	icon.secret = secret
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	node.focus_entered.connect(icon.queue_redraw)
	node.focus_exited.connect(icon.queue_redraw)
	node.custom_minimum_size = Vector2(0, 36)
	node.focus_mode = Control.FOCUS_ALL
	node.add_theme_color_override("font_color", Color("e7f7ff"))
	node.add_theme_color_override("font_placeholder_color", Color("b7d7e2"))
	return node


func _open_step(page: Control, step: int) -> void:
	_hide_pages()
	dock.step = step
	dock.show()
	page.show()
	backdrop.wash = "cinema"
	backdrop.queue_redraw()
	stage.set_mode("title")
	_stage_live(true)
	_preview_ship(selected_class if step > 0 else stage.featured)
	dock.fit(get_viewport().get_visible_rect().size)


func _preview_ship(id: String) -> void:
	dock.show_hull(id)
	if selected_id == "":
		dock.ship_name = dock.hull.callsign
	stage.preview_hull(id)


func _show_login() -> void:
	_open_step(login_plate, 0)
	_set_create_mode(false)
	auth_status.text = ""
	password_edit.clear()
	confirm_edit.clear()


func _show_ships() -> void:
	creating_ship = false
	_clear_choices(ships_list)
	fly.hide()
	commission.hide()
	_ship_layout(0)
	_open_step(ships_box, 1)
	ships_status.text = "Loading motherships…"
	waiting = "/api/motherships"
	Online.list_motherships()


func _show_worlds() -> void:
	if chosen_ship == "":
		chosen_ship = Online.mothership_id
	_clear_choices(worlds_list)
	_world_layout(0)
	_open_step(worlds_box, 2)
	worlds_status.text = "Loading worlds…"
	waiting = "/api/worlds"
	Online.list_worlds()


func _clear_choices(list: VBoxContainer) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	list.get_parent().scroll_vertical = 0


func _submit_login() -> void:
	auth_status.text = "Signing in…"
	waiting = "/api/login"
	Online.login(email_edit.text, password_edit.text)


func _submit_register() -> void:
	if password_edit.text != confirm_edit.text:
		auth_status.text = "The passwords do not match."
		return
	auth_status.text = "Creating the account…"
	waiting = "/api/register"
	Online.register(email_edit.text, password_edit.text)


func _sign_out() -> void:
	Online.logout()
	chosen_ship = ""
	dock.ship_name = ""
	selected_id = ""
	selected_class = "kestrel"
	_show_root()


func _on_online(path: String, ok: bool, data: Dictionary) -> void:
	if path in ["/api/login", "/api/register", "/api/session"]:
		if path != waiting:
			return
		if not ok:
			auth_status.text = str(data.get("error", "Sign in failed."))
			if path == "/api/session":
				_show_login()
			return
		password_edit.text = ""
		confirm_edit.text = ""
		_show_ships()
		return
	if path == "/api/motherships":
		if data.has("mothership"):
			if not ok:
				ships_status.text = str(data.get("error", "Could not commission that mothership."))
				return
			Online.list_motherships()
			return
		if ships_box.visible:
			_fill_ships(ok, data)
		return
	if path == "/api/worlds" and worlds_box.visible:
		_fill_worlds(ok, data)
		return
	if path.ends_with("/enter"):
		if not ok:
			worlds_status.text = str(data.get("error", "World 1 did not open."))
			return
		enter_world.emit(data)


func _fill_ships(ok: bool, data: Dictionary) -> void:
	_clear_choices(ships_list)
	fly.hide()
	commission.hide()
	if not ok:
		ships_status.text = str(data.get("error","Could not load motherships."))
		return
	var rows: Array = data.get("motherships", [])
	ships_status.text = Online.email if Online.email != "" else "Select a ship to preview its hull."
	_ship_layout(rows.size())
	commission.visible = rows.size() < 8
	if rows.is_empty():
		ships_status.text = "Commission a mothership to get started."
		return
	var active: Departure.Choice
	for ship in rows:
		var id := str(ship.get("class_id","vesper"))
		if not Yard.HULLS.has(id):
			id = "vesper"
		var hull: Dictionary = Game.defs.ships[id]
		var button := Departure.Choice.new()
		var uid := str(ship.get("id",""))
		button.ship_id = uid
		button.class_id = id
		button.title = str(ship.get("name", hull.callsign))
		button.subtitle = str(hull.class_name)
		button.art = Silhouette.portrait(id)
		button.badge = "SAVED" if ship.get("has_save", false) else "NEW"
		button.tooltip_text = button.title + "   /   " + button.subtitle
		button.disabled = uid == ""
		button.fit(dock.unit)
		button.pressed.connect(_select_ship.bind(button))
		ships_list.add_child(button)
		if not button.disabled and (active == null or uid == selected_id):
			active = button
	if active != null:
		_select_ship(active)
		var scroll := ships_list.get_parent() as ScrollContainer
		scroll.call_deferred("ensure_control_visible", active)


func _select_ship(button: Departure.Choice) -> void:
	selected_class = button.class_id
	selected_id = button.ship_id
	for item in ships_list.get_children():
		item.selected = button == item
		item.queue_redraw()
	dock.ship_name = button.title
	fly.text = "Fly " + button.title
	fly.tooltip_text = button.title
	fly.show()
	_preview_ship(selected_class)


func _slot_scale() -> float:
	if ScreenKit.wants_touch():
		return clampf(ScreenKit.view_per_window(), 1.0, 2.4)
	return 1.0


func _begin_create() -> void:
	if not creating_account:
		_set_create_mode(true)
		auth_status.text = ""
		return
	_submit_register()


func _login_back() -> void:
	if creating_account:
		_set_create_mode(false)
		auth_status.text = ""
		confirm_edit.text = ""
		return
	_show_root()


func _set_create_mode(on: bool) -> void:
	creating_account = on
	dock.creating = on
	dock.queue_redraw()
	dock.put(login_plate, auth_status, Rect2(0, 401 if on else 304, 480, 57), 17)
	dock.put(login_plate, create_button, Rect2(0, 465, 302, 59), 21)
	dock.put(login_plate, login_back, Rect2(314, 465, 166, 59), 20)
	confirm_edit.visible = on
	sign_in_button.visible = not on
	if on:
		for state in ["normal", "hover", "pressed"]:
			create_button.add_theme_stylebox_override(state, sign_in_button.get_theme_stylebox(state))
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			create_button.add_theme_color_override(key, sign_in_button.get_theme_color(key))
	else:
		for state in ["normal", "hover", "pressed"]:
			create_button.remove_theme_stylebox_override(state)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			create_button.remove_theme_color_override(key)
	login_back.text = "Back to sign in" if on else "Back"


func _pick_ship(ship_id: String) -> void:
	chosen_ship = ship_id
	Online.mothership_id = ship_id
	_show_worlds()


func _fill_worlds(ok: bool, data: Dictionary) -> void:
	_clear_choices(worlds_list)
	if not ok:
		worlds_status.text = str(data.get("error", "Could not load worlds."))
		return
	var rows: Array = data.get("worlds", [])
	_world_layout(rows.size())
	worlds_status.text = "No worlds available." if rows.is_empty() else ""
	for world in rows:
		var id := str(world.get("id",""))
		var status := str(world.get("status",""))
		var pilots := int(world.get("pilots", 0))
		var button := Departure.Choice.new()
		button.world = true
		button.title = str(world.get("name","World"))
		button.subtitle = "%d pilot%s aboard" % [pilots,"" if pilots == 1 else "s"]
		button.badge = status.to_upper()
		button.art = SectorArt.texture("vellum")
		button.disabled = status != "available" or chosen_ship == "" or id == ""
		button.fit(dock.unit)
		button.pressed.connect(_enter_listed.bind(id))
		worlds_list.add_child(button)


func _enter_listed(world_id: String) -> void:
	worlds_status.text = "Entering %s…" % world_id
	waiting = "/api/worlds/%s/enter" % world_id
	Online.enter_world(world_id, chosen_ship)


func _show_register() -> void:
	_hide_pages()
	register.show()
	_stage_live(false)


func _show_chart() -> void:
	_hide_pages()
	chart.open()
	_stage_live(false)


func _stage_live(live: bool) -> void:
	stage_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if live else SubViewport.UPDATE_DISABLED


func _choose(class_id: String) -> void:
	if creating_ship and Online.signed_in():
		creating_ship = false
		_show_ships()
		ships_status.text = "Commissioning…"
		Online.create_mothership(class_id)
		return
	start_game.emit(class_id)


func _card(class_id: String) -> PanelContainer:
	var hull: Dictionary = Game.defs.ships[class_id]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(260.0, 278.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.add_theme_stylebox_override("panel", ThemeKit.card(Color(str(hull.get("accent", "#3ec8e0")))))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	if ScreenKit.wants_touch() or get_viewport().get_visible_rect().size.x < 980.0:
		box.add_child(_portrait(class_id, 120 * _slot_scale()))
	box.add_child(ThemeKit.heading(str(hull.callsign), 20))
	box.add_child(ThemeKit.label(str(hull.class_name), 13, Color("5ad7f0")))
	var blurb := ThemeKit.label(str(hull.select_blurb), 15, Color("d9e3f2"))
	blurb.custom_minimum_size.x = 240.0
	blurb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	box.add_child(blurb)
	var stats := Fit.stats(Game.defs, {"class_id": class_id, "modules": []})
	box.add_child(ThemeKit.label(
		"Hull %d   Hold %d   Yaw %.0f°/s" % [int(hull.hp), stats.cargo_cap, stats.yaw_deg],
		15,
		Color("8ec4d4")
	))
	var choose := ThemeKit.primary("Take the %s" % hull.callsign)
	choose.set_meta("class_id", class_id)
	choose.custom_minimum_size.y = 52.0
	choose.mouse_filter = Control.MOUSE_FILTER_STOP
	choose.focus_mode = Control.FOCUS_ALL
	choose.pressed.connect(_choose.bind(class_id))
	# WebView touch input is not consistent across Android browsers. Handle a
	# direct screen-touch release as a backup to Godot's mouse emulation while
	# ignoring the duplicate mouse release when emulation is enabled.
	var touch_latched := false
	choose.gui_input.connect(func(event: InputEvent):
		if event is InputEventScreenTouch:
			if event.pressed:
				touch_latched = true
			elif touch_latched:
				touch_latched = false
				_choose(class_id)
	)
	box.add_child(choose)
	return card


class NavGlyph extends Control:
	var symbol: String
	var accent: Color

	func _draw() -> void:
		var col := Color("052337") if symbol in ["launch","depart"] else accent
		var k := size.y / 54.0
		var tag := ""
		match symbol:
			"launch": tag = "ONLINE"
			"range": tag = "LAB"
			"planet": tag = "EXPLORE"
			"duel": tag = "1 VS 1"
			"wing": tag = "%d WAVES" % Gauntlet.WAVES.size()
		if not tag.is_empty():
			var button := get_parent() as Button
			var font := button.get_theme_font("font")
			var title_end := button.get_theme_stylebox("normal").content_margin_left + font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
			var px := roundi(14 * k)
			var width := ThemeKit.CONSOLE.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 18 * k
			var box := Rect2(size.x - 43 * k - width, size.y * .5 - 10 * k, width, 20 * k)
			if box.position.x > title_end + 6 * k:
				draw_rect(box, Color(col, .09))
				draw_rect(box, Color(col, .35), false, 1.)
				draw_string(ThemeKit.CONSOLE, box.position + Vector2(0., 15 * k), tag, HORIZONTAL_ALIGNMENT_CENTER, width, px, col)
		draw_set_transform(Vector2(29 * k, size.y / 2), 0, Vector2.ONE * k)
		draw_circle(Vector2.ZERO, 19., Color(col, .09))
		draw_arc(Vector2.ZERO, 19., .4, 5.89, 42, Color(col, .45), 1., true)
		draw_line(Vector2(31, -11), Vector2(31, 11), Color(col, .40), 1.3, true)
		match symbol:
			"launch","depart":
				draw_polyline(PackedVector2Array([Vector2(-10, 9), Vector2(0, -10), Vector2(10, 9), Vector2(0, 4), Vector2(-10, 9)]), col, 2, true)
			"planet":
				draw_circle(Vector2.ZERO,9,col,false,1.6,true)
				draw_line(Vector2(-14,5),Vector2(14,-5),col,2,true)
			"range":
				for i in 3:
					draw_polyline(PackedVector2Array([Vector2(-10,i*6-9),Vector2(0,i*6-3),Vector2(10,i*6-9)]),col,1.7,true)
			"duel":
				draw_arc(Vector2.ZERO, 8, 0, TAU, 32, col, 1.7, true)
				for axis in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
					draw_line(axis * 5, axis * 12, col, 1.7, true)
			"fleet":
				for offset in [Vector2.ZERO, Vector2(-8, 8), Vector2(8, 8)]:
					draw_polyline(PackedVector2Array([offset + Vector2(-5, -1), offset + Vector2(0, -10), offset + Vector2(5, -1)]), col, 2, true)
			"wing":
				for i in 3:
					draw_polyline(PackedVector2Array([Vector2(-9, 9 - i * 6), Vector2(0, 2 - i * 6), Vector2(9, 9 - i * 6)]), col, 1.8, true)
			"chart":
				var points := PackedVector2Array([Vector2(-9, 6), Vector2(0, -8), Vector2(9, 5), Vector2(-9, 6)])
				draw_polyline(points, col, 1.4, true)
				for p in points:
					draw_circle(p, 3, col, true, -1, true)
			"exit":
				draw_arc(Vector2.ZERO, 9, -1, PI + 1, 32, col, 1.7, true)
				draw_line(Vector2(0, -11), Vector2.ZERO, col, 2)
			"log":
				draw_arc(Vector2.ZERO, 9, 0, TAU, 32, col, 1.7, true)
				draw_polyline(PackedVector2Array([Vector2(0, -6), Vector2.ZERO, Vector2(4, 3)]), col, 2, true)
		draw_set_transform(Vector2(size.x - 25 * k, size.y / 2), 0, Vector2.ONE * k)
		draw_polyline(PackedVector2Array([Vector2(-3, -5), Vector2(2, 0), Vector2(-3, 5)]), col, 1.6, true)


class Backdrop extends Control:
	var wash := "left"
	var show_region := true
	var fade := GradientTexture2D.new()

	func _init() -> void:
		fade.gradient = Gradient.new()
		fade.gradient.colors = PackedColorArray([Color("020917fb"), Color("030c1900")])
		fade.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		fade.width = 512
		fade.height = 2
		fade.fill_to = Vector2.RIGHT

	func _draw() -> void:
		var portrait := size.aspect() < 1.15
		draw_set_transform(Vector2(size.x, 0), PI * .5)
		draw_texture_rect(fade, Rect2(0, 0, size.y * .24, size.x), false, Color(1, 1, 1, .76))
		draw_set_transform(Vector2(0, size.y), -PI * .5)
		var amount := .8 if portrait or wash == "bottom" else .24
		if wash == "cinema":
			amount = .09
		draw_texture_rect(fade, Rect2(0, 0, size.y * amount, size.x), false)
		if wash != "left":
			return
		draw_set_transform(Vector2.ZERO)
		if not portrait:
			draw_texture_rect(fade, Rect2(0, 0, size.x * .56, size.y), false)
		if not show_region:
			return
		var k := minf(2.5, ScreenKit.view_per_window())
		draw_set_transform(Vector2(size.x * .07, 42 * k), 0, Vector2.ONE * k)
		var amber := Color("ffc076")
		for i in 3:
			var x := 9 * i
			draw_line(Vector2(x, 7), Vector2(x + 7, -7), amber, 4, true)
		draw_set_transform(Vector2(size.x * .07, 42 * k))
		draw_string(ThemeKit.CONSOLE, Vector2(38, 6) * k, "A S H E N    R E A C H", HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * k), Color("c6e9ff"))


func _show_guide() -> void:
	_hide_pages()
	var guide := preload("res://ui/field_guide.gd").new()
	root.add_child(guide)
	guide.closed.connect(func():
		guide.queue_free()
		_show_register()
	)
