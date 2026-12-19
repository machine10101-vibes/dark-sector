extends CanvasLayer

signal start_game(class_id: String)
signal start_duel
signal continue_game
signal enter_world(payload: Dictionary)
signal quit_game
signal chart_changed

var root_box: VBoxContainer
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
var ships_list: VBoxContainer
var worlds_status: Label
var worlds_list: VBoxContainer
var chosen_ship := ""
var creating_ship := false
var waiting := ""
var select_row: GridContainer
var select_scroll: ScrollContainer
var select_spacer: Control
var chrome: Panel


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
	root_box.custom_minimum_size = Vector2(460, 280)
	root_box.add_theme_constant_override("separation", 8)
	root.add_child(root_box)
	root_box.add_child(ThemeKit.label("ASHEN REACH", 13, Color("5ad7f0")))
	root_box.add_child(ThemeKit.label("DARK SECTOR", 46, Color("f4fdff")))
	root_box.add_child(ThemeKit.label("Sign in, take a mothership, and fly World 1 with the other captains.", 15, Color("b7d7e2")))
	var enter := ThemeKit.primary("Enter the Reach")
	enter.pressed.connect(_enter_reach)
	root_box.add_child(enter)
	continue_button = ThemeKit.button("Continue log")
	continue_button.visible = false
	continue_button.pressed.connect(func(): continue_game.emit())
	root_box.add_child(continue_button)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	root_box.add_child(actions)
	var duel := ThemeKit.button("Quick duel")
	duel.pressed.connect(func(): start_duel.emit())
	actions.add_child(duel)
	var fleet := ThemeKit.button("Fleet register")
	fleet.pressed.connect(_show_register)
	actions.add_child(fleet)
	var chart_button := ThemeKit.button("Reach chart")
	chart_button.pressed.connect(_show_chart)
	root_box.add_child(chart_button)
	root_box.add_child(_hull_strip())
	var quit := ThemeKit.button("Leave")
	quit.pressed.connect(func(): quit_game.emit())
	if not OS.has_feature("web"):
		root_box.add_child(quit)
	full_button = ThemeKit.button("Full screen")
	full_button.pressed.connect(_toggle_fullscreen)
	root.add_child(full_button)
	select_box = VBoxContainer.new()
	select_box.add_theme_constant_override("separation", 8)
	select_box.visible = false
	root.add_child(select_box)
	select_box.add_child(ThemeKit.label("COMMISSION", 13, Color("5ad7f0")))
	select_box.add_child(ThemeKit.label("Choose a mothership", 28, Color("f4fdff")))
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
	var touch := ScreenKit.wants_touch()
	var menu_h := maxf(430.0, root_box.get_combined_minimum_size().y)
	var menu_w := screen.x * 0.9 if touch else 500.0
	root_box.position = Vector2(screen.x * 0.05, maxf(28.0, (screen.y - menu_h) * 0.5))
	root_box.size = Vector2(menu_w, menu_h)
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
			select_scroll.custom_minimum_size = Vector2(0, 0 if stacked else 228)
	for box in [login_box, ships_box, worlds_box]:
		var panel_h := maxf(360.0, box.get_combined_minimum_size().y)
		var wide: bool = box == ships_box and not touch
		var panel_w := screen.x * 0.9 if touch else (640.0 if wide else 500.0)
		panel_h = minf(panel_h, screen.y - 48.0)
		box.position = Vector2(screen.x * 0.05, maxf(24.0, (screen.y - panel_h) * 0.5))
		box.size = Vector2(panel_w, panel_h)
	_place_chrome()
	register.position = Vector2(36, 36)
	register.size = screen - Vector2(72, 72)
	chart.position = Vector2(28, 18)
	chart.size = screen - Vector2(56, 36)
	if full_button != null:
		var finger := ScreenKit.finger() if ScreenKit.wants_touch() else 40.0
		full_button.size = Vector2(maxf(180.0, finger * 2.6), maxf(40.0, finger * 0.72))
		full_button.position = Vector2(screen.x - full_button.size.x - 16.0, 16.0)
		full_button.text = ScreenKit.fullscreen_label()
		if ScreenKit.wants_touch():
			full_button.add_theme_font_size_override("font_size", int(finger * 0.28))
	backdrop.queue_redraw()


func _touch_menu() -> void:
	if not ScreenKit.wants_touch():
		return
	var finger := ScreenKit.finger()
	for box in [root_box, select_box, login_box, ships_box, worlds_box]:
		if box == null:
			continue
		_touch_branch(box, finger)


func _touch_branch(node: Node, finger: float) -> void:
	if node is Button:
		var button := node as Button
		button.custom_minimum_size = Vector2(button.custom_minimum_size.x, finger * 0.78)
		if not button.has_meta("base_font"):
			button.set_meta("base_font", button.get_theme_font_size("font_size"))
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
	select_box.hide()
	login_box.hide()
	ships_box.hide()
	worlds_box.hide()
	register.hide()
	chart.hide()


func _show_root() -> void:
	_hide_pages()
	root_box.show()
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
	login_box = _panel()
	login_box.add_child(ThemeKit.label("ACCOUNT", 13, Color("5ad7f0")))
	login_box.add_child(ThemeKit.label("Sign in", 28, Color("f4fdff")))
	login_box.add_child(ThemeKit.label("Use the email and password for this account.", 14, Color("b7d7e2")))
	email_edit = _field("Email", false)
	password_edit = _field("Password", true)
	confirm_edit = _field("Confirm password", true)
	login_box.add_child(email_edit)
	login_box.add_child(password_edit)
	login_box.add_child(confirm_edit)
	auth_status = ThemeKit.label("", 14, Color("ffb4a2"))
	login_box.add_child(auth_status)
	var sign_in := ThemeKit.primary("Sign in")
	sign_in.pressed.connect(_submit_login)
	var create := ThemeKit.button("Create account")
	create.pressed.connect(_submit_register)
	var back := ThemeKit.button("Back")
	back.pressed.connect(_show_root)
	login_box.add_child(sign_in)
	login_box.add_child(create)
	login_box.add_child(back)
	password_edit.text_submitted.connect(func(_text): _submit_login())
	root.add_child(login_box)


func _build_ships() -> void:
	ships_box = _panel()
	ships_box.add_child(ThemeKit.label("HANGAR", 13, Color("5ad7f0")))
	ships_box.add_child(ThemeKit.label("Motherships", 28, Color("f4fdff")))
	ships_box.add_child(ThemeKit.label("Choose a saved mothership, or commission a new keel.", 14, Color("b7d7e2")))
	ships_status = ThemeKit.label("", 14, Color("ffb4a2"))
	ships_box.add_child(ships_status)
	ships_list = VBoxContainer.new()
	ships_list.add_theme_constant_override("separation", 8)
	ships_box.add_child(ships_list)
	var commission := ThemeKit.primary("Commission a mothership")
	commission.pressed.connect(func():
		creating_ship = true
		_show_select()
	)
	var sign_out := ThemeKit.button("Sign out")
	sign_out.pressed.connect(_sign_out)
	ships_box.add_child(commission)
	ships_box.add_child(sign_out)
	root.add_child(ships_box)


func _build_worlds() -> void:
	worlds_box = _panel()
	worlds_box.add_child(ThemeKit.label("DEPARTURE", 13, Color("5ad7f0")))
	worlds_box.add_child(ThemeKit.label("Worlds", 28, Color("f4fdff")))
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
	if chrome == null:
		return
	var box: Control = null
	for candidate in [root_box, login_box, ships_box, worlds_box]:
		if candidate != null and candidate.visible:
			box = candidate
			break
	chrome.visible = box != null and not select_box.visible
	if box == null:
		return
	chrome.position = box.position - Vector2(16, 14)
	chrome.size = box.size + Vector2(32, 28)


func _hull_strip() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for class_id in ["vesper", "anvil", "kestrel"]:
		var hull: Dictionary = Game.defs.ships[class_id]
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(_portrait(class_id, 72))
		var name := ThemeKit.label(str(hull.callsign), 13, Color("e7f7ff"))
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(name)
		row.add_child(cell)
	return row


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
	backdrop.wash = "left"
	backdrop.queue_redraw()
	stage.set_mode("title")
	_stage_live(true)
	_place_chrome()
	auth_status.text = ""
	password_edit.text = ""
	confirm_edit.text = ""


func _show_ships() -> void:
	creating_ship = false
	_hide_pages()
	ships_box.show()
	backdrop.wash = "left"
	backdrop.queue_redraw()
	stage.set_mode("title")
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
	backdrop.wash = "left"
	backdrop.queue_redraw()
	stage.set_mode("title")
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
	if rows.is_empty():
		ships_status.text = "No motherships yet. Commission one to enter World 1."
		ships_list.add_child(_hull_strip())
		_touch_menu()
		call_deferred("_fit")
		return
	ships_status.text = Online.email
	for row in rows:
		ships_list.add_child(_ship_card(row))
	_touch_menu()
	call_deferred("_fit")


func _ship_card(ship: Dictionary) -> PanelContainer:
	var class_id := str(ship.get("class_id", "vesper"))
	if not Game.defs.ships.has(class_id):
		class_id = "vesper"
	var hull: Dictionary = Game.defs.ships[class_id]
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", ThemeKit.card(Color(str(hull.get("accent", "#3ec8e0")))))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var art := _portrait(class_id, 88)
	art.custom_minimum_size = Vector2(196, 88)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(art)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 2)
	row.add_child(copy)
	copy.add_child(ThemeKit.label(str(ship.get("name", hull.callsign)), 20, Color("f4fdff")))
	copy.add_child(ThemeKit.label("%s  ·  %s" % [hull.callsign, hull.class_name], 13, Color("5ad7f0")))
	var saved := bool(ship.get("has_save", false))
	copy.add_child(ThemeKit.label("Log on the account" if saved else "Fresh keel, no log yet", 13, Color("9fd0c8")))
	var take := ThemeKit.primary("Fly")
	take.custom_minimum_size = Vector2(88, 40)
	take.size_flags_horizontal = Control.SIZE_SHRINK_END
	take.pressed.connect(_pick_ship.bind(str(ship.get("id", ""))))
	row.add_child(take)
	return card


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
	var portrait_h := 120.0 if ScreenKit.wants_touch() or get_viewport().get_visible_rect().size.x < 980.0 else 64.0
	box.add_child(_portrait(class_id, portrait_h))
	box.add_child(ThemeKit.label(str(hull.callsign), 22, Color("f4fdff")))
	box.add_child(ThemeKit.label(str(hull.class_name), 13, Color("5ad7f0")))
	box.add_child(ThemeKit.label(str(hull.select_blurb), 13, Color("d9d0c2")))
	var stats := Fit.stats(Game.defs, {"class_id": class_id, "modules": []})
	box.add_child(ThemeKit.label(
		"Hull %d   Hold %d   Yaw %.0f°/s" % [int(hull.hp), stats.cargo_cap, stats.yaw_deg],
		13,
		Color("8ec4d4")
	))
	var choose := ThemeKit.primary("Take the %s" % hull.callsign)
	choose.pressed.connect(_choose.bind(class_id))
	box.add_child(choose)
	return card


class Backdrop extends Control:
	var wash := "left"

	func _draw() -> void:
		if wash == "bottom":
			draw_rect(Rect2(0, 0, size.x, 96), Color(0.01, 0.03, 0.05, 0.55))
			var fade_top := size.y * 0.52
			var fade_h := size.y * 0.16
			for i in 12:
				var t := float(i) / 11.0
				draw_rect(Rect2(0, fade_top + fade_h * float(i) / 12.0, size.x, fade_h / 12.0 + 1.0), Color(0.01, 0.025, 0.04, 0.78 * t))
			draw_rect(Rect2(0, fade_top + fade_h, size.x, size.y - fade_top - fade_h), Color(0.01, 0.025, 0.04, 0.78))
		else:
			draw_rect(Rect2(0, 0, minf(680, size.x * 0.56), size.y), Color(0.01, 0.03, 0.05, 0.22))
		draw_line(Vector2(28, 18), Vector2(size.x - 28, 18), Color(0.35, 0.84, 0.94, 0.7), 1.0)
		draw_line(Vector2(28, size.y - 18), Vector2(size.x - 28, size.y - 18), Color(0.35, 0.84, 0.94, 0.7), 1.0)
		draw_string(ThemeDB.fallback_font, Vector2(36, size.y - 28), "WORLD 1  ·  OPEN", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("8ec4d4"))
