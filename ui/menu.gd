extends CanvasLayer

signal start_game(class_id: String)
signal start_duel
signal continue_game
signal quit_game
signal chart_changed

var root_box: VBoxContainer
var select_box: Control
var register: Control
var chart: Control
var continue_button: Button
var full_button: Button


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
	root_box.add_child(ThemeKit.label("Duel a Red Keel ace or take a ship into the Reach.", 14, Color("8ec4d4")))
	var duel := ThemeKit.button("Quick duel")
	duel.add_theme_color_override("font_color", Color("85efff"))
	duel.pressed.connect(func(): start_duel.emit())
	root_box.add_child(duel)
	var new_game := ThemeKit.button("New keel")
	new_game.pressed.connect(func(): _show_select())
	continue_button = ThemeKit.button("Continue log")
	continue_button.pressed.connect(func(): continue_game.emit())
	var quit := ThemeKit.button("Leave")
	quit.pressed.connect(func(): quit_game.emit())
	root_box.add_child(new_game)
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
	select_box.add_child(ThemeKit.label("Choose the keel. The other two stay in someone else's yard.", 16, Color("8ec4d4")))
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
	back.pressed.connect(func(): _show_root())
	select_box.add_child(back)
	register = preload("res://ui/fleet_register.gd").new()
	register.closed.connect(_show_root)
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
	register.position = Vector2(36, 36)
	register.size = screen - Vector2(72, 72)
	chart.position = Vector2(28, 18)
	chart.size = screen - Vector2(56, 36)
	if full_button != null:
		var finger := ScreenKit.finger() if ScreenKit.wants_touch() else 40.0
		full_button.size = Vector2(maxf(180.0, finger * 2.6), maxf(40.0, finger * 0.72))
		full_button.position = Vector2(screen.x - full_button.size.x - 16.0, 16.0)
		full_button.text = ScreenKit.fullscreen_label()
	backdrop.queue_redraw()


func _touch_menu() -> void:
	if not ScreenKit.wants_touch():
		return
	var finger := ScreenKit.finger()
	for box in [root_box, select_box]:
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
	for child in node.get_children():
		_touch_branch(child, finger)


func _toggle_fullscreen() -> void:
	ScreenKit.toggle_fullscreen()
	if full_button != null:
		full_button.text = ScreenKit.fullscreen_label()


func show_root() -> void:
	_show_root()
	show()


func _show_root() -> void:
	root_box.show()
	select_box.hide()
	register.hide()
	chart.hide()
	backdrop.wash = "left"
	backdrop.queue_redraw()
	stage.set_mode("title")
	_stage_live(true)
	var has := Game.has_save()
	continue_button.disabled = not has
	continue_button.text = "Continue log" if has else "No log on the slate"


func _show_select() -> void:
	root_box.hide()
	register.hide()
	chart.hide()
	select_box.show()
	backdrop.wash = "bottom"
	backdrop.queue_redraw()
	stage.set_mode("select")
	_stage_live(true)


func _show_register() -> void:
	root_box.hide()
	select_box.hide()
	chart.hide()
	register.show()
	_stage_live(false)


func _show_chart() -> void:
	root_box.hide()
	select_box.hide()
	register.hide()
	chart.open()
	_stage_live(false)


func _stage_live(live: bool) -> void:
	stage_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if live else SubViewport.UPDATE_DISABLED


func _choose(class_id: String) -> void:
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
