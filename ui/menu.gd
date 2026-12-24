extends CanvasLayer

signal start_game(class_id: String)
signal start_duel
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
var login_box: VBoxContainer
var ships_box: VBoxContainer
var worlds_box: VBoxContainer
var register: Control
var chart: Control
var continue_button: Button
var full_button: Button
var email_edit: LineEdit
var password_edit: LineEdit
var confirm_edit: LineEdit
var auth_status: Label
var ships_status: Label
var ships_list: HBoxContainer
var worlds_status: Label
var worlds_list: VBoxContainer
var chosen_ship := ""
var creating_ship := false
var waiting := ""
var select_row: GridContainer
var select_scroll: ScrollContainer
var select_spacer: Control
var chrome: Panel
var login_mark: VBoxContainer
var ships_mark: VBoxContainer
var sign_out_button: Button
var creating_account := false
var sign_in_button: Button
var create_button: Button
var login_back: Button
var login_plate: Panel
var email_caption: Label
var password_caption: Label
var confirm_caption: Label
var login_title: Label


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
	chrome = Panel.new()
	chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chrome.add_theme_stylebox_override("panel", ThemeKit.glass())
	root.add_child(chrome)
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
	var duel := ThemeKit.button("Quick duel")
	duel.pressed.connect(func(): start_duel.emit())
	_navigation(duel, "duel")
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
	select_box = VBoxContainer.new()
	select_box.add_theme_constant_override("separation", 8)
	select_box.visible = false
	root.add_child(select_box)
	select_box.add_child(ThemeKit.label("COMMISSION", 13, Color("5ad7f0")))
	select_box.add_child(ThemeKit.heading("Choose a mothership", 25))
	select_box.add_child(ThemeKit.label("Needle scouts, Barn hauls, Beak fights. The yard fit comes with the keel.", 14, Color("b7d7e2")))
	select_spacer = Control.new()
	select_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	select_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	select_box.add_child(select_spacer)
	select_scroll = ScrollContainer.new()
	select_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	select_box.add_child(select_scroll)
	select_row = GridContainer.new()
	select_row.columns = 3
	select_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	select_row.add_theme_constant_override("h_separation", 12)
	select_row.add_theme_constant_override("v_separation", 12)
	select_scroll.add_child(select_row)
	for class_id in ["vesper", "anvil", "kestrel"]:
		select_row.add_child(_card(class_id))
	var back := ThemeKit.button("Back")
	back.pressed.connect(func(): _show_ships() if creating_ship else _show_root())
	select_box.add_child(back)
	_build_login()
	_build_ships()
	_build_worlds()
	login_mark = _wordmark()
	root.add_child(login_mark)
	ships_mark = _wordmark()
	root.add_child(ships_mark)
	Online.finished.connect(_on_online)
	register = preload("res://ui/fleet_register.gd").new()
	register.closed.connect(_show_root)
	root.add_child(register)
	chart = preload("res://ui/reach_chart.gd").new()
	chart.closed.connect(_show_root)
	chart.changed.connect(func(): chart_changed.emit())
	chart.hide()
	root.add_child(chart)
	# Wrapped labels report a one-character-wide minimum until the first layout.
	for box in [root_box, select_box, register, login_box, ships_box, worlds_box]:
		box.minimum_size_changed.connect(_fit, CONNECT_DEFERRED)
	_show_root()
	get_viewport().size_changed.connect(_fit)
	call_deferred("_fit")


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
	_scale_marks()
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
	if login_plate != null:
		login_plate.visible = login_box != null and login_box.visible
	if login_box != null:
		var login_w := minf(460.0, screen.x * 0.9)
		if touch:
			login_w = minf(screen.x * 0.86, 460.0 * ScreenKit.view_per_window())
		var login_h := maxf(280.0, login_box.get_combined_minimum_size().y)
		login_h = minf(login_h, screen.y - 150.0)
		login_box.size = Vector2(login_w, login_h)
		var login_top := (mark_y + login_mark.size.y + 12.0) if touch else 108.0
		login_box.position = Vector2((screen.x - login_w) * 0.5, maxf(login_top, (screen.y - login_h) * 0.42))
		if login_plate != null:
			login_plate.position = login_box.position - Vector2(18, 16)
			login_plate.size = login_box.size + Vector2(36, 32)
	if login_mark != null:
		var mark_w := screen.x * 0.72 if touch else minf(420.0, screen.x * 0.8)
		login_mark.size = Vector2(mark_w, 110.0 if touch else 72.0)
		login_mark.position = Vector2((screen.x - login_mark.size.x) * 0.5, mark_y)
	if ships_box != null:
		var ships_top := (mark_y + 156.0) if touch else 96.0
		ships_box.position = Vector2(24, ships_top)
		ships_box.size = Vector2(screen.x - 48, screen.y - ships_top - 72.0)
	if ships_mark != null:
		var ships_mark_w := screen.x * 0.72 if touch else minf(420.0, screen.x * 0.8)
		ships_mark.size = Vector2(ships_mark_w, 110.0 if touch else 72.0)
		ships_mark.position = Vector2((screen.x - ships_mark.size.x) * 0.5, mark_y)
	if worlds_box != null:
		var world_w := minf(520.0, screen.x * 0.9)
		var world_h := minf(maxf(280.0, worlds_box.get_combined_minimum_size().y), screen.y - 80.0)
		worlds_box.size = Vector2(world_w, world_h)
		worlds_box.position = Vector2((screen.x - world_w) * 0.5, maxf(36.0, (screen.y - world_h) * 0.5))
	_place_chrome()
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
		if ScreenKit.wants_touch():
			full_button.add_theme_font_size_override("font_size", int(finger * 0.28))
		if touch:
			mark_y = full_button.position.y + full_button.size.y + 10.0
			if portrait:
				select_box.position.y = mark_y
				select_box.size.y = screen.y - mark_y - 14
			if login_mark != null and login_mark.visible:
				login_mark.position.y = mark_y
			if ships_mark != null and ships_mark.visible:
				ships_mark.position.y = mark_y
			if login_box != null and login_box.visible:
				login_box.position.y = maxf(login_box.position.y, mark_y + login_mark.size.y + 12.0)
				if login_plate != null:
					login_plate.position = login_box.position - Vector2(18, 16)
			if ships_box != null and ships_box.visible:
				ships_box.position.y = mark_y + ships_mark.size.y + 32.0
				ships_box.size.y = screen.y - ships_box.position.y - 72.0
	backdrop.queue_redraw()


func _scale_marks() -> void:
	if not ScreenKit.wants_touch():
		return
	var finger := ScreenKit.finger()
	for mark in [login_mark, ships_mark]:
		if mark != null:
			_touch_branch(mark, finger)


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
	for box in [root_box, preview, select_box, login_box, ships_box, worlds_box]:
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


func _hide_pages() -> void:
	root_box.hide()
	preview.hide()
	chrome.hide()
	select_box.hide()
	login_box.hide()
	if login_plate != null:
		login_plate.hide()
	ships_box.hide()
	worlds_box.hide()
	if login_mark != null:
		login_mark.hide()
	if ships_mark != null:
		ships_mark.hide()
	register.hide()
	chart.hide()


func _show_root() -> void:
	_hide_pages()
	root_box.show()
	preview.show()
	backdrop.wash = "left"
	backdrop.queue_redraw()
	stage.set_mode("title")
	_stage_live(true)
	_place_chrome()


func _show_select() -> void:
	_hide_pages()
	select_box.show()
	backdrop.wash = "bottom"
	backdrop.queue_redraw()
	stage.set_mode("select")
	_stage_live(true)
	_place_chrome()


func _enter_reach() -> void:
	if Online.signed_in():
		waiting = "/api/session"
		auth_status.text = "Checking the account…"
		Online.refresh_session()
		_show_login()
		return
	_show_login()


func _build_login() -> void:
	login_plate = Panel.new()
	login_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	login_plate.add_theme_stylebox_override("panel", ThemeKit.login_panel())
	login_plate.visible = false
	root.add_child(login_plate)
	login_box = _panel()
	login_box.custom_minimum_size = Vector2(400, 240)
	login_box.add_theme_constant_override("separation", 8)
	login_title = ThemeKit.heading("LOG IN TO YOUR ACCOUNT", 15)
	login_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	login_box.add_child(login_title)
	email_caption = ThemeKit.label("EMAIL", 12, Color("9eb4c0"))
	login_box.add_child(email_caption)
	email_edit = _field("Email", false)
	password_caption = ThemeKit.label("PASSWORD", 12, Color("9eb4c0"))
	password_edit = _field("Password", true)
	confirm_caption = ThemeKit.label("CONFIRM PASSWORD", 12, Color("9eb4c0"))
	confirm_edit = _field("Confirm password", true)
	login_box.add_child(email_edit)
	login_box.add_child(password_caption)
	login_box.add_child(password_edit)
	login_box.add_child(confirm_caption)
	login_box.add_child(confirm_edit)
	auth_status = ThemeKit.label("", 14, Color("ffb4a2"))
	auth_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	login_box.add_child(auth_status)
	sign_in_button = ThemeKit.primary("Sign in")
	sign_in_button.pressed.connect(_submit_login)
	create_button = ThemeKit.button("Create account")
	create_button.pressed.connect(_begin_create)
	login_back = ThemeKit.button("Back")
	login_back.pressed.connect(_login_back)
	login_box.add_child(sign_in_button)
	login_box.add_child(create_button)
	login_box.add_child(login_back)
	password_edit.text_submitted.connect(func(_text): _submit_login() if not creating_account else _submit_register())
	confirm_edit.text_submitted.connect(func(_text): _submit_register())
	root.add_child(login_box)
	_set_create_mode(false)


func _build_ships() -> void:
	ships_box = _panel()
	ships_box.custom_minimum_size = Vector2(640, 360)
	ships_box.add_theme_constant_override("separation", 10)
	ships_status = ThemeKit.label("", 14, Color("d5e7ef"))
	ships_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ships_box.add_child(ships_status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ships_box.add_child(scroll)
	ships_list = HBoxContainer.new()
	ships_list.alignment = BoxContainer.ALIGNMENT_CENTER
	ships_list.add_theme_constant_override("separation", 14)
	ships_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ships_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(ships_list)
	sign_out_button = ThemeKit.button("Sign out")
	sign_out_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sign_out_button.custom_minimum_size = Vector2(180, 36)
	sign_out_button.pressed.connect(_sign_out)
	ships_box.add_child(sign_out_button)
	root.add_child(ships_box)


func _build_worlds() -> void:
	worlds_box = _panel()
	worlds_box.add_child(ThemeKit.label("DEPARTURE", 13, Color("5ad7f0")))
	worlds_box.add_child(ThemeKit.heading("Worlds", 28))
	worlds_box.add_child(ThemeKit.label("World 1 is open. More worlds will list here later.", 14, Color("b7d7e2")))
	worlds_status = ThemeKit.label("", 14, Color("ffb4a2"))
	worlds_box.add_child(worlds_status)
	worlds_list = VBoxContainer.new()
	worlds_list.add_theme_constant_override("separation", 8)
	worlds_box.add_child(worlds_list)
	var back := ThemeKit.button("Motherships")
	back.pressed.connect(_show_ships)
	worlds_box.add_child(back)
	root.add_child(worlds_box)


func _panel() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(460, 280)
	box.add_theme_constant_override("separation", 10)
	box.visible = false
	return box


func _place_chrome() -> void:
	chrome.visible = worlds_box.visible
	if not chrome.visible:
		return
	chrome.position = worlds_box.position - Vector2(16, 14)
	chrome.size = worlds_box.size + Vector2(32, 28)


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
	node.custom_minimum_size = Vector2(0, 36)
	node.focus_mode = Control.FOCUS_ALL
	node.add_theme_color_override("font_color", Color("e7f7ff"))
	node.add_theme_color_override("font_placeholder_color", Color("b7d7e2"))
	return node


func _show_login() -> void:
	_hide_pages()
	login_box.show()
	login_plate.show()
	login_mark.show()
	backdrop.wash = "cinema"
	backdrop.queue_redraw()
	stage.set_mode("login")
	_stage_live(true)
	_place_chrome()
	_set_create_mode(false)
	auth_status.text = ""
	password_edit.text = ""
	confirm_edit.text = ""
	call_deferred("_fit")


func _show_ships() -> void:
	creating_ship = false
	_hide_pages()
	ships_box.show()
	ships_mark.show()
	backdrop.wash = "cinema"
	backdrop.queue_redraw()
	stage.set_mode("hangar")
	_stage_live(true)
	_place_chrome()
	ships_status.text = "Loading motherships…"
	waiting = "/api/motherships"
	Online.list_motherships()


func _show_worlds() -> void:
	if chosen_ship == "":
		chosen_ship = Online.mothership_id
	_hide_pages()
	worlds_box.show()
	backdrop.wash = "cinema"
	backdrop.queue_redraw()
	stage.set_mode("hangar")
	_stage_live(true)
	_place_chrome()
	worlds_status.text = "Loading worlds…"
	waiting = "/api/worlds"
	Online.list_worlds()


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
	for child in ships_list.get_children():
		child.queue_free()
	if not ok:
		ships_status.text = str(data.get("error", "Could not load motherships."))
		return
	var rows: Array = data.get("motherships", [])
	ships_status.text = Online.email if Online.email != "" else "Choose a mothership"
	if rows.is_empty():
		ships_status.text = "No motherships yet. Commission one to enter World 1."
	for row in rows:
		ships_list.add_child(_ship_card(row))
	if rows.size() < 8:
		ships_list.add_child(_empty_slot())
	_touch_menu()
	call_deferred("_fit")


func _ship_card(ship: Dictionary) -> PanelContainer:
	var class_id := str(ship.get("class_id", "vesper"))
	if not Game.defs.ships.has(class_id):
		class_id = "vesper"
	var hull: Dictionary = Game.defs.ships[class_id]
	var card := PanelContainer.new()
	card.custom_minimum_size = _slot_size()
	card.add_theme_stylebox_override("panel", ThemeKit.slot(Color(str(hull.get("accent", "#3ec8e0")))))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var title := ThemeKit.heading(str(ship.get("name", hull.callsign)), 18)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var art_h := 124.0 * _slot_scale()
	var plate := HullPlate.new()
	plate.custom_minimum_size.y = art_h
	plate.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(plate)
	var art := _portrait(class_id, art_h)
	plate.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var klass := ThemeKit.label("%s  ·  %s" % [hull.callsign, hull.class_name], 13, Color("5ad7f0"))
	klass.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(klass)
	var saved := bool(ship.get("has_save", false))
	var log := ThemeKit.label("Saved flight" if saved else "New keel", 14, Color("9fd0c8"))
	log.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(log)
	var spec := ThemeKit.label("BASE HULL  %d     HOLD  %d" % [hull.hp, hull.cargo], 15, Color("f4cf94"))
	spec.add_theme_font_override("font", ThemeKit.CONSOLE)
	spec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(spec)
	var take := ThemeKit.primary("Fly")
	take.pressed.connect(_pick_ship.bind(str(ship.get("id", ""))))
	box.add_child(take)
	return card


func _slot_scale() -> float:
	if ScreenKit.wants_touch():
		return clampf(ScreenKit.view_per_window(), 1.0, 2.4)
	return 1.0


func _slot_size() -> Vector2:
	var scale := _slot_scale()
	return Vector2(270.0 * scale, 340.0 * scale)


func _empty_slot() -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = _slot_size()
	card.add_theme_stylebox_override("panel", ThemeKit.slot(Color("3a5560")))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	var title := ThemeKit.heading("Commission", 17, Color("d5e7ef"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var plus := ThemeKit.label("+", 64, Color("8ec4d4"))
	plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plus.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(plus)
	var hint := ThemeKit.label("Add a mothership", 13, Color("9eb4c0"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	var add := ThemeKit.button("Commission a mothership")
	add.pressed.connect(func():
		creating_ship = true
		_show_select()
	)
	box.add_child(add)
	return card


func _wordmark() -> VBoxContainer:
	var mark := VBoxContainer.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_theme_constant_override("separation", 0)
	mark.visible = false
	var title := ThemeKit.heading("DARK SECTOR", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := ThemeKit.label("A S H E N    R E A C H", 14, Color("8ec4d4"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.add_child(title)
	mark.add_child(sub)
	return mark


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
	if login_title != null:
		login_title.text = "CREATE YOUR ACCOUNT" if on else "LOG IN TO YOUR ACCOUNT"
	if confirm_caption != null:
		confirm_caption.visible = on
	if confirm_edit != null:
		confirm_edit.visible = on
	if sign_in_button != null:
		sign_in_button.visible = not on
	if create_button != null:
		create_button.text = "Create account"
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
	if login_back != null:
		login_back.text = "Back to sign in" if on else "Back"


func _pick_ship(ship_id: String) -> void:
	chosen_ship = ship_id
	Online.mothership_id = ship_id
	_show_worlds()


func _fill_worlds(ok: bool, data: Dictionary) -> void:
	for child in worlds_list.get_children():
		child.queue_free()
	if not ok:
		worlds_status.text = str(data.get("error", "Could not load worlds."))
		return
	worlds_status.text = ""
	for row in data.get("worlds", []):
		var world: Dictionary = row
		var pilots := int(world.get("pilots", 0))
		var button := ThemeKit.button("%s  ·  %s  ·  %d aboard" % [world.get("name", "World"), world.get("status", ""), pilots])
		var open := str(world.get("status", "")) == "available"
		button.disabled = not open or chosen_ship == ""
		button.pressed.connect(_enter_listed.bind(str(world.get("id", ""))))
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
		for child in ships_list.get_children():
			child.queue_free()
		Online.create_mothership(class_id)
		return
	start_game.emit(class_id)


func _card(class_id: String) -> PanelContainer:
	var hull: Dictionary = Game.defs.ships[class_id]
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", ThemeKit.card(Color(str(hull.get("accent", "#3ec8e0")))))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	if ScreenKit.wants_touch() or get_viewport().get_visible_rect().size.x < 980.0:
		box.add_child(_portrait(class_id, 120 * _slot_scale()))
	box.add_child(ThemeKit.heading(str(hull.callsign), 20))
	box.add_child(ThemeKit.label(str(hull.class_name), 13, Color("5ad7f0")))
	var blurb := ThemeKit.label(str(hull.select_blurb), 15, Color("d9e3f2"))
	blurb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(blurb)
	var stats := Fit.stats(Game.defs, {"class_id": class_id, "modules": []})
	box.add_child(ThemeKit.label(
		"Hull %d   Hold %d   Yaw %.0f°/s" % [int(hull.hp), stats.cargo_cap, stats.yaw_deg],
		15,
		Color("8ec4d4")
	))
	var choose := ThemeKit.primary("Take the %s" % hull.callsign)
	choose.pressed.connect(_choose.bind(class_id))
	box.add_child(choose)
	return card


class HullPlate extends Control:
	func _draw() -> void:
		var board := Rect2(Vector2.ZERO, size).grow(-4)
		Silhouette.drafting_grid(self, board, 32)
		draw_arc(board.get_center(), minf(size.x, size.y) * .4, 0, TAU, 96, Color("5ad7f044"), 1.3, true)


class NavGlyph extends Control:
	var symbol: String
	var accent: Color

	func _draw() -> void:
		var col := Color("052337") if symbol == "launch" else accent
		var k := size.y / 54.0
		var tag := ""
		match symbol:
			"launch": tag = "ONLINE"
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
			"launch":
				draw_polyline(PackedVector2Array([Vector2(-10, 9), Vector2(0, -10), Vector2(10, 9), Vector2(0, 4), Vector2(-10, 9)]), col, 2, true)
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
