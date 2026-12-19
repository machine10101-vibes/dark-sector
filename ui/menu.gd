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
	root_box = VBoxContainer.new()
	root_box.custom_minimum_size = Vector2(520, 280)
	root_box.add_theme_constant_override("separation", 10)
	root.add_child(root_box)
	root_box.add_child(ThemeKit.label("DARK SECTOR", 42, Color("e7f7ff")))
	root_box.add_child(ThemeKit.label("ASHEN REACH", 16, Color("5ad7f0")))
	root_box.add_child(ThemeKit.label("Sign in, choose a mothership, and enter World 1.", 14, Color("8ec4d4")))
	var enter := ThemeKit.button("Enter the Reach")
	enter.pressed.connect(_enter_reach)
	root_box.add_child(enter)
	var duel := ThemeKit.button("Quick duel")
	duel.add_theme_color_override("font_color", Color("85efff"))
	duel.pressed.connect(func(): start_duel.emit())
	root_box.add_child(duel)
	continue_button = ThemeKit.button("Continue log")
	continue_button.visible = false
	continue_button.pressed.connect(func(): continue_game.emit())
	var quit := ThemeKit.button("Leave")
	quit.pressed.connect(func(): quit_game.emit())
	root_box.add_child(continue_button)
	var fleet := ThemeKit.button("Fleet register")
	fleet.pressed.connect(_show_register)
	root_box.add_child(fleet)
	var chart_button := ThemeKit.button("Reach chart")
	chart_button.pressed.connect(_show_chart)
	root_box.add_child(chart_button)
	if not OS.has_feature("web"):
		root_box.add_child(quit)
	full_button = ThemeKit.button("Full screen")
	full_button.pressed.connect(_toggle_fullscreen)
	root.add_child(full_button)
	select_box = VBoxContainer.new()
	select_box.add_theme_constant_override("separation", 8)
	select_box.visible = false
	root.add_child(select_box)
	select_box.add_child(ThemeKit.label("Commission a mothership. Needle, Barn, or Beak.", 16, Color("8ec4d4")))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	select_box.add_child(spacer)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	select_box.add_child(row)
	for class_id in ["vesper", "anvil", "kestrel"]:
		row.add_child(_card(class_id))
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
	var menu_h := maxf(430.0, root_box.get_combined_minimum_size().y)
	var menu_w := screen.x * 0.9 if ScreenKit.wants_touch() else 520.0
	root_box.position = Vector2(screen.x * 0.05, maxf(24.0, (screen.y - menu_h) * 0.5))
	root_box.size = Vector2(menu_w, menu_h)
	select_box.position = Vector2(28, 18)
	select_box.size = screen - Vector2(56, 32)
	for box in [login_box, ships_box, worlds_box]:
		var panel_h := maxf(360.0, box.get_combined_minimum_size().y)
		var panel_w := screen.x * 0.9 if ScreenKit.wants_touch() else 520.0
		box.position = Vector2(screen.x * 0.05, maxf(24.0, (screen.y - panel_h) * 0.5))
		box.size = Vector2(panel_w, panel_h)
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
		button.add_theme_font_size_override("font_size", int(finger * 0.28))
	elif node is Label:
		var label := node as Label
		label.add_theme_font_size_override("font_size", int(finger * 0.32))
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


func _show_select() -> void:
	_hide_pages()
	select_box.show()
	backdrop.wash = "bottom"
	backdrop.queue_redraw()
	stage.set_mode("select")
	_stage_live(true)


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
	login_box.add_child(ThemeKit.label("SIGN IN", 28, Color("e7f7ff")))
	login_box.add_child(ThemeKit.label("Use the email and password for this account.", 14, Color("8ec4d4")))
	email_edit = _field("Email", false)
	password_edit = _field("Password", true)
	confirm_edit = _field("Confirm password", true)
	login_box.add_child(email_edit)
	login_box.add_child(password_edit)
	login_box.add_child(confirm_edit)
	auth_status = ThemeKit.label("", 14, Color("ffb4a2"))
	login_box.add_child(auth_status)
	var sign_in := ThemeKit.button("Sign in")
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
	ships_box.add_child(ThemeKit.label("MOTHERSHIPS", 28, Color("e7f7ff")))
	ships_box.add_child(ThemeKit.label("Choose a saved mothership, or commission a new one.", 14, Color("8ec4d4")))
	ships_status = ThemeKit.label("", 14, Color("ffb4a2"))
	ships_box.add_child(ships_status)
	ships_list = VBoxContainer.new()
	ships_list.add_theme_constant_override("separation", 8)
	ships_box.add_child(ships_list)
	var commission := ThemeKit.button("Commission a mothership")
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
	worlds_box.add_child(ThemeKit.label("WORLDS", 28, Color("e7f7ff")))
	worlds_box.add_child(ThemeKit.label("World 1 is open. More worlds will list here later.", 14, Color("8ec4d4")))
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
	box.custom_minimum_size = Vector2(520, 280)
	box.add_theme_constant_override("separation", 10)
	box.visible = false
	return box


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
		return
	ships_status.text = Online.email
	for row in rows:
		var ship: Dictionary = row
		var label := "%s  ·  %s" % [ship.get("name", "Mothership"), "Saved" if ship.get("has_save", false) else "New"]
		var button := ThemeKit.button(label)
		button.pressed.connect(_pick_ship.bind(str(ship.get("id", ""))))
		ships_list.add_child(button)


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
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	box.add_child(ThemeKit.label(str(hull.callsign), 22))
	box.add_child(ThemeKit.label(str(hull.class_name), 13, Color("5ad7f0")))
	var yard: Array = hull.yard
	if not yard.is_empty():
		box.add_child(ThemeKit.label("Yard: " + str(Game.defs.modules[yard[0]].name), 13, Color("9fd0c8")))
	box.add_child(ThemeKit.label(str(hull.select_blurb), 13, Color("d9d0c2")))
	var stats := Fit.stats(Game.defs, {"class_id": class_id, "modules": []})
	box.add_child(ThemeKit.label(
		"Yaw %.0f°/s. Mass %.0f. Hold %d. Signature %s." % [stats.yaw_deg, stats.mass, stats.cargo_cap, stats.signature_word],
		13,
		Color("8ec4d4")
	))
	var craft_bits: Array = []
	for entry in hull.starting_craft:
		craft_bits.append("%d %s" % [int(entry.count), str(Game.defs.craft[entry.id].name)])
	box.add_child(ThemeKit.label("Rack: " + ", ".join(craft_bits), 13, Color("9fd0c8")))
	var choose := ThemeKit.button("Take the %s" % hull.callsign)
	choose.pressed.connect(_choose.bind(class_id))
	box.add_child(choose)
	return card


class Backdrop extends Control:
	var wash := "left"

	func _draw() -> void:
		if wash == "bottom":
			draw_rect(Rect2(0, 0, size.x, 72), Color(0.02, 0.03, 0.05, 0.5))
			draw_rect(Rect2(0, size.y * 0.5, size.x, size.y * 0.5), Color(0.02, 0.03, 0.05, 0.55))
		else:
			draw_rect(Rect2(0, 0, minf(560, size.x * 0.46), size.y), Color(0.02, 0.03, 0.05, 0.42))
		draw_line(Vector2(40, 22), Vector2(size.x - 40, 22), Color("5ad7f0"), 1.0)
		draw_line(Vector2(40, size.y - 22), Vector2(size.x - 40, size.y - 22), Color("5ad7f0"), 1.0)
