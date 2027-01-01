class_name KeelHangar
extends CanvasLayer

signal launch
signal back

const ORDER := ["vesper", "anvil", "kestrel"]

const Yard := preload("res://ui/berth_world.gd")
var viewport: SubViewport
var world: Node3D
var shown := ""
var list: VBoxContainer
var callsign: Label
var detail: Label
var blurb: Label
var launch_button: Button
var rows: Dictionary = {}
var loadout: Label
var readings: Control


func _ready() -> void:
	layer = 40
	var root := Control.new()
	root.name = "hangar"
	root.theme = ThemeKit.build()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.transparent_bg = false
	viewport.handle_input_locally = false
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	world = Yard.new()
	viewport.add_child(world)
	visibility_changed.connect(func(): world.set_process(visible))
	var plate := TextureRect.new()
	plate.name = "plate"
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	plate.texture = viewport.get_texture()
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(plate)
	var shade := Control.new()
	shade.name = "shade"
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.draw.connect(_shade.bind(shade))
	root.add_child(shade)
	var brand := Control.new()
	brand.name = "brand"
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand.draw.connect(func():
		brand.draw_texture_rect(preload("res://ui/brand/emblem.png"), Rect2(0, 0, 48, 48), false)
		brand.draw_texture_rect(preload("res://ui/brand/wordmark.png"), Rect2(58, 10, 220, 28), false)
	)
	root.add_child(brand)
	var leave := ThemeKit.button("Back")
	leave.name = "back"
	leave.pressed.connect(func() -> void: back.emit())
	root.add_child(leave)
	var panel := PanelContainer.new()
	panel.name = "roster"
	var surface := ThemeKit.glass()
	surface.bg_color = Color("06121ef5")
	surface.border_color = Color("2c576b")
	panel.add_theme_stylebox_override("panel", surface)
	root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var heading := ThemeKit.label("SHIPYARD     /     CHOOSE A HULL", 16, Silhouette.CYAN)
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	column.add_child(heading)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	column.add_child(list)
	readings = Control.new()
	readings.custom_minimum_size.y = 118
	readings.draw.connect(_readings)
	column.add_child(readings)
	loadout = ThemeKit.label("", 17)
	loadout.clip_text = true
	loadout.max_lines_visible = 3
	loadout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(loadout)
	var footer := ThemeKit.label("Each hull keeps its own cargo and fittings.", 16, Silhouette.STEEL)
	footer.custom_minimum_size = Vector2(280, 36)
	column.add_child(footer)
	var enter := VBoxContainer.new()
	enter.name = "enter"
	enter.add_theme_constant_override("separation", 4)
	enter.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(enter)
	callsign = ThemeKit.label("", 32, Color("f2fcff"))
	callsign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	callsign.autowrap_mode = TextServer.AUTOWRAP_OFF
	callsign.custom_minimum_size = Vector2(480, 40)
	enter.add_child(callsign)
	detail = ThemeKit.label("", 17, Color("8aecff"))
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_OFF
	detail.custom_minimum_size = Vector2(480, 20)
	enter.add_child(detail)
	blurb = ThemeKit.label("", 15, Color("bbcfdd"))
	blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blurb.custom_minimum_size = Vector2(480, 52)
	enter.add_child(blurb)
	launch_button = ThemeKit.primary("Launch")
	launch_button.custom_minimum_size = Vector2(300, 60)
	launch_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	launch_button.pressed.connect(func() -> void: launch.emit())
	enter.add_child(launch_button)
	get_viewport().size_changed.connect(_fit)
	_fit()


func open() -> void:
	show()
	var active := str(Game.sim.active_berth)
	if active == "":
		active = str(Game.sim.player.class_id)
	_show_keel(active)


func _fill() -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	rows.clear()
	var owned: Dictionary = {}
	for row in Game.sim.berths:
		owned[str(row.class_id)] = row.ship
	for class_id in ORDER:
		var button := Button.new()
		button.accessibility_name = ("Select " if owned.has(class_id) else "Commission ") + str(Game.sim.defs.ships[class_id].callsign)
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(280, 92)
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		button.draw.connect(_row.bind(button, class_id, owned.get(class_id, {})))
		if owned.has(class_id):
			button.pressed.connect(_show_keel.bind(class_id))
		else:
			button.pressed.connect(_commission.bind(class_id))
		button.add_theme_stylebox_override("normal", _row_style(class_id == shown and owned.has(class_id)))
		button.add_theme_stylebox_override("hover", _row_style(true))
		button.add_theme_stylebox_override("pressed", _row_style(true))
		list.add_child(button)
		rows[class_id] = button
	launch_button.disabled = not owned.has(shown)


func _row(button: Button, id: String, ship: Dictionary) -> void:
	var font := button.get_theme_font("font", "Label")
	var hull: Dictionary = Game.sim.defs.ships[id]
	var shapes := Silhouette.shapes_of(Game.sim.defs, ship.get("modules", []))
	var region := Rect2(10, 11, 114, 70)
	Silhouette.drafting_grid(button, region, 16)
	var health := float(ship.get("hp", 1)) / maxf(1.0, float(ship.get("max_hp", 1)))
	Silhouette.preview(button, id, shapes, health, Vector2.ZERO, region.grow(-3))
	var status := "Commission  +" if ship.is_empty() else "Hull  %d%%" % roundi(health * 100)
	var extra := 4 if button.size.x > 420. else 0
	var color := Silhouette.AMBER if ship.is_empty() or health < 0.72 else Silhouette.CYAN
	button.draw_string(font, Vector2(138, 30), hull.callsign, HORIZONTAL_ALIGNMENT_LEFT, -1, 18 + extra)
	button.draw_string(font, Vector2(138, 51), hull.class_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13 + extra, Silhouette.STEEL)
	button.draw_string(font, Vector2(138, 74), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 14 + extra, color)


func _readings() -> void:
	if shown.is_empty():
		return
	var stats := Fit.stats(Game.sim.defs, Game.sim.player)
	var values := {"HOLD": stats.cargo_cap, "SENSOR": stats.sensor, "YAW  °/S": stats.yaw_deg, "SPARE POWER": stats.power_spare}
	var font := readings.get_theme_font("font", "Label")
	var cell := readings.size.x * 0.5
	var i := 0
	for key in values:
		var p := Vector2(cell * (i % 2), 53 * floori(i / 2.0))
		readings.draw_rect(Rect2(p, Vector2(cell - 2, 51)), Color("102638"))
		readings.draw_string(font, p + Vector2(12, 18), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Silhouette.STEEL)
		readings.draw_string(font, p + Vector2(12, 42), "%.0f" % values[key], HORIZONTAL_ALIGNMENT_LEFT, -1, 21)
		i += 1
	readings.draw_line(Vector2(0, 117), Vector2(readings.size.x, 117), Color("2c576b"))


func _show_keel(class_id: String) -> void:
	if not Game.sim.adopt(class_id):
		return
	shown = class_id
	var hull: Dictionary = Game.sim.defs.ships[class_id]
	callsign.text = str(hull.callsign).to_upper()
	launch_button.text = "Launch " + str(hull.callsign)
	detail.text = str(hull.get("class_name", ""))
	blurb.text = str(hull.get("select_blurb", ""))
	var parts: Array = []
	for id in Game.sim.player.modules:
		var part := str(Game.sim.defs.modules[id].name)
		if id in Game.sim.player.get("sheared", []):
			part += " (sheared)"
		parts.append(part)
	loadout.text = "FITTINGS\n" + ("Stock keel" if parts.is_empty() else "   ·   ".join(parts))
	readings.queue_redraw()
	world.show_keel(class_id, Game.sim.player.modules)
	_frame_loadout()
	_fill()


# Frame the whole rotating assembly in the left pane, including long spines and
# paired pods. The yard resets the stock hull's transform on each selection.
func _frame_loadout() -> void:
	if shown.is_empty():
		return
	var model: MeshInstance3D = world.hulls[shown].hull
	var bounds := model.mesh.get_aabb()
	for part in model.get_children():
		if not part.is_queued_for_deletion() and part.get_meta("kind", "") == "part":
			bounds = bounds.merge(part.transform * part.mesh.get_aabb())
	var span := minf(15.0, 8.4 * Vector2(viewport.size).aspect())
	var factor := span / bounds.size.length()
	model.scale = Vector3.ONE * factor
	model.position = -bounds.get_center() * factor


func _commission(class_id: String) -> void:
	if Game.sim.commission(class_id):
		Game.write_save()
		_show_keel(class_id)


func _fit() -> void:
	var screen := get_viewport().get_visible_rect().size
	if screen.x < 32 or screen.y < 32:
		return
	var root := get_node("hangar")
	var roster: Control = root.get_node("roster")
	var enter: Control = root.get_node("enter")
	var plate: TextureRect = root.get_node("plate")
	var stacked := screen.aspect() < 1.22
	var unit := minf((screen.x - 64.) / 520., screen.y / 1300.) if stacked else minf(1.45, minf(screen.x / 940., screen.y / 720.))
	var side := 0. if stacked else 400. * unit
	var width := screen.x - side
	var header := 90. * unit
	var footer := 218. * unit
	var panel_height := 656. * unit if stacked else screen.y - 32.
	var bottom := screen.y - footer
	roster.scale = Vector2.ONE * unit
	roster.size = Vector2(520. if stacked else 372., panel_height / unit)
	roster.position = Vector2((width - 520. * unit) * .5, bottom - panel_height) if stacked else Vector2(width + 12. * unit, 16.)
	enter.scale = Vector2.ONE * unit
	enter.size = Vector2(520, 210)
	enter.position = Vector2((width - 520. * unit) * .5, bottom)
	var brand: Control = root.get_node("brand")
	brand.position = Vector2(24, 21) * unit
	brand.scale = Vector2.ONE * unit
	var back: Button = root.get_node("back")
	back.scale = Vector2.ONE * unit
	back.position = Vector2(width - 160. * unit, 16. * unit)
	back.size = Vector2(136, 58)
	plate.position = Vector2(0, header)
	plate.size = Vector2(width, (roster.position.y if stacked else bottom) - header)
	viewport.size = Vector2i(plate.size * minf(1., minf(1600. / width, 900. / plate.size.y)))
	_frame_loadout()
	root.get_node("shade").queue_redraw()


func _shade(node: Control) -> void:
	var stage: Rect2 = get_node("hangar/plate").get_rect()
	node.draw_rect(Rect2(0, 0, node.size.x, stage.position.y), Color("04101c"))
	node.draw_rect(Rect2(0, stage.end.y, node.size.x, node.size.y - stage.end.y), Color("071320"))
	node.draw_rect(Rect2(stage.end.x, 0, node.size.x - stage.end.x, node.size.y), Color("040c14"))
	Silhouette.corners(node, stage.grow(-12), Silhouette.CYAN, 16)


func _row_style(on: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("14364a") if on else Color("0d2131")
	box.border_color = Color("5ad7f0") if on else Color("2a5d6c")
	box.set_border_width_all(1)
	box.border_width_left = 3 if on else 1
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box
