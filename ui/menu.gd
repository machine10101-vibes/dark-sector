extends CanvasLayer

signal start_game(class_id: String)
signal continue_game
signal quit_game
signal chart_changed

var root_box: VBoxContainer
var select_box: Control
var register: Control
var chart: Control
var continue_button: Button


var backdrop: Control
var station := TextureRect.new()
var root: Control


func _ready() -> void:
	layer = 30
	backdrop = Backdrop.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	root = Control.new()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = ThemeKit.build()
	add_child(root)
	station.texture = SectorArt.texture("latch")
	station.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	station.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	station.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(station)
	root_box = VBoxContainer.new()
	root_box.visibility_changed.connect(func(): station.visible = root_box.visible)
	root_box.custom_minimum_size = Vector2(520, 280)
	root_box.add_theme_constant_override("separation", 10)
	root.add_child(root_box)
	root_box.add_child(ThemeKit.label("DARK SECTOR", 42, Color("e6d7bf")))
	root_box.add_child(ThemeKit.label("ASHEN REACH", 16, Color("8a7344")))
	root_box.add_child(ThemeKit.label("One keel. The Reach is a place, not a menu.", 14, Color("b7ab96")))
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
	select_box = VBoxContainer.new()
	select_box.add_theme_constant_override("separation", 8)
	select_box.visible = false
	root.add_child(select_box)
	select_box.add_child(ThemeKit.label("Choose the keel. The other two stay in someone else's yard.", 16, Color("cbb892")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
	backdrop.position = Vector2.ZERO
	backdrop.size = screen
	root.position = Vector2.ZERO
	root.size = screen
	root_box.position = Vector2(screen.x * 0.05, (screen.y - 430.0) * 0.5)
	root_box.size = Vector2(520, 430)
	station.position = Vector2(root_box.position.x + 534, 46)
	station.size = screen - station.position - Vector2(42, 46)
	select_box.position = Vector2(28, 18)
	select_box.size = screen - Vector2(56, 32)
	register.position = Vector2(36, 36)
	register.size = screen - Vector2(72, 72)
	chart.position = Vector2(28, 18)
	chart.size = screen - Vector2(56, 36)
	backdrop.queue_redraw()


func show_root() -> void:
	_show_root()
	show()


func _show_root() -> void:
	root_box.show()
	select_box.hide()
	register.hide()
	chart.hide()
	var has := Game.has_save()
	continue_button.disabled = not has
	continue_button.text = "Continue log" if has else "No log on the slate"


func _show_select() -> void:
	root_box.hide()
	register.hide()
	chart.hide()
	select_box.show()


func _show_register() -> void:
	root_box.hide()
	select_box.hide()
	chart.hide()
	register.show()


func _show_chart() -> void:
	root_box.hide()
	select_box.hide()
	register.hide()
	chart.open()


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
	box.add_child(ThemeKit.label(str(hull.class_name), 13, Color("8a7344")))
	var portrait := TextureRect.new()
	portrait.texture = Silhouette.portrait(class_id)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(portrait)
	var previews := HBoxContainer.new()
	previews.add_theme_constant_override("separation", 4)
	previews.add_child(_preview(class_id, [], "As launched"))
	var yard: Array = hull.yard
	if not yard.is_empty():
		previews.add_child(_preview(class_id, [str(yard[0])], "+ " + str(Game.defs.modules[yard[0]].name)))
	box.add_child(previews)
	box.add_child(ThemeKit.label(str(hull.select_blurb), 13, Color("d9d0c2")))
	var stats := Fit.stats(Game.defs, {"class_id": class_id, "modules": []})
	box.add_child(ThemeKit.label(
		"Yaw %.0f°/s. Mass %.0f. Hold %d. Signature %s." % [stats.yaw_deg, stats.mass, stats.cargo_cap, stats.signature_word],
		13,
		Color("cbb892")
	))
	var craft_bits: Array = []
	for entry in hull.starting_craft:
		craft_bits.append("%d %s" % [int(entry.count), str(Game.defs.craft[entry.id].name)])
	box.add_child(ThemeKit.label("Rack: " + ", ".join(craft_bits), 13, Color("9fd0c8")))
	var choose := ThemeKit.button("Take the %s" % hull.callsign)
	choose.pressed.connect(_choose.bind(class_id))
	box.add_child(choose)
	return card


func _preview(class_id: String, modules: Array, caption: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var preview := KeelPreview.new()
	preview.class_id = class_id
	preview.modules = modules
	preview.custom_minimum_size = Vector2(140, 110)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(preview)
	var label := ThemeKit.label(caption, 12, Color("cbb892"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(label)
	return col


class Backdrop extends Control:
	func _draw() -> void:
		SectorArt.sky(self, Rect2(Vector2.ZERO, size))
		draw_line(Vector2(40, 22), Vector2(size.x - 40, 22), Color("8a7344"), 1.0)
		draw_line(Vector2(40, size.y - 22), Vector2(size.x - 40, size.y - 22), Color("8a7344"), 1.0)


class KeelPreview extends Control:
	var class_id := "vesper"
	var modules: Array = []

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		if Game.defs.is_empty() or size.x < 4.0:
			return
		var shapes: Array = Silhouette.shapes_of(Game.defs, modules)
		var fitted := Silhouette.shapes_of(Game.defs, Game.defs.ships[class_id].yard)
		Silhouette.preview(self, class_id, shapes, 1.0, Silhouette.bounds(class_id, fitted).size)
