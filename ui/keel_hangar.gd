class_name KeelHangar
extends CanvasLayer

signal launch
signal back

const ORDER := ["vesper", "anvil", "kestrel"]

var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var meshes: Dictionary = {}
var rig: Node3D
var shown := ""
var list: VBoxContainer
var callsign: Label
var detail: Label
var blurb: Label
var launch_button: Button
var rows: Dictionary = {}


func _ready() -> void:
	layer = 40
	var root := Control.new()
	root.name = "hangar"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	viewport = SubViewport.new()
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	_sky()
	var plate := TextureRect.new()
	plate.name = "plate"
	plate.set_anchors_preset(Control.PRESET_FULL_RECT)
	plate.texture = viewport.get_texture()
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(plate)
	var shade := Control.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.draw.connect(_shade.bind(shade))
	root.add_child(shade)
	var brand := ThemeKit.label("DARK SECTOR", 28, Color("f4ecdf"))
	brand.name = "brand"
	brand.autowrap_mode = TextServer.AUTOWRAP_OFF
	root.add_child(brand)
	var sub := ThemeKit.label("Choose a keel", 14, Color("8a7344"))
	sub.name = "sub"
	sub.autowrap_mode = TextServer.AUTOWRAP_OFF
	root.add_child(sub)
	var leave := ThemeKit.button("Back")
	leave.name = "back"
	leave.pressed.connect(func() -> void: back.emit())
	root.add_child(leave)
	var panel := PanelContainer.new()
	panel.name = "roster"
	panel.theme = ThemeKit.build()
	root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var heading := ThemeKit.label("SHIPS", 13, Color("8a7344"))
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	column.add_child(heading)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	column.add_child(list)
	var footer := ThemeKit.label("A log holds one Reach and every keel you commission.", 12, Color("8a8070"))
	footer.custom_minimum_size = Vector2(280, 36)
	column.add_child(footer)
	var enter := VBoxContainer.new()
	enter.name = "enter"
	enter.add_theme_constant_override("separation", 4)
	enter.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(enter)
	callsign = ThemeKit.label("", 34, Color("f4ecdf"))
	callsign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	callsign.autowrap_mode = TextServer.AUTOWRAP_OFF
	callsign.custom_minimum_size = Vector2(480, 40)
	enter.add_child(callsign)
	detail = ThemeKit.label("", 14, Color("e7c56a"))
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_OFF
	detail.custom_minimum_size = Vector2(480, 20)
	enter.add_child(detail)
	blurb = ThemeKit.label("", 14, Color("d7c4a3"))
	blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blurb.custom_minimum_size = Vector2(480, 72)
	enter.add_child(blurb)
	launch_button = ThemeKit.button("Launch")
	launch_button.custom_minimum_size = Vector2(280, 48)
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
	_fill()


func _fill() -> void:
	for child in list.get_children():
		child.queue_free()
	rows.clear()
	var owned: Dictionary = {}
	for row in Game.sim.berths:
		owned[str(row.class_id)] = row.ship
	for class_id in ORDER:
		var hull: Dictionary = Game.sim.defs.ships[class_id]
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(280, 78)
		button.add_theme_font_size_override("font_size", 15)
		if owned.has(class_id):
			var ship: Dictionary = owned[class_id]
			var ratio := int(round(100.0 * float(ship.hp) / maxf(1.0, float(ship.max_hp))))
			var fitted: Array = []
			var relics: Array[String] = []
			for module_id in ship.get("modules", []):
				var mod: Dictionary = Game.sim.defs.modules.get(str(module_id), {})
				if mod.get("slot") == "Relic":
					relics.append(mod.name)
				elif not mod.is_empty():
					fitted.append(str(mod.name))
			if not relics.is_empty():
				fitted.append("Rare cores: %d" % relics.size())
				button.tooltip_text = "\n".join(relics)
				button.clip_text = true
			var fit := "bare" if fitted.is_empty() else ", ".join(fitted)
			button.text = "  %s\n  %s    hull %d%%\n  %s" % [str(hull.callsign), str(hull.get("class_name", "")), ratio, fit]
			button.pressed.connect(_show_keel.bind(class_id))
		else:
			button.text = "  Commission\n  %s" % str(hull.callsign)
			button.pressed.connect(_commission.bind(class_id))
		button.add_theme_stylebox_override("normal", _row_style(class_id == shown and owned.has(class_id)))
		button.add_theme_stylebox_override("hover", _row_style(true))
		button.add_theme_stylebox_override("pressed", _row_style(true))
		list.add_child(button)
		rows[class_id] = button
	launch_button.disabled = not owned.has(shown)


func _show_keel(class_id: String) -> void:
	if not Game.sim.adopt(class_id):
		return
	shown = class_id
	var hull: Dictionary = Game.sim.defs.ships[class_id]
	callsign.text = str(hull.callsign)
	detail.text = str(hull.get("class_name", ""))
	blurb.text = str(hull.get("select_blurb", ""))
	_mount(class_id, Game.sim.player.modules)
	_fill()


func _commission(class_id: String) -> void:
	if Game.sim.commission(class_id):
		Game.write_save()
		_show_keel(class_id)


func _mount(class_id: String, modules: Array) -> void:
	if rig != null:
		rig.queue_free()
	rig = Node3D.new()
	world.add_child(rig)
	var hull := MeshInstance3D.new()
	hull.mesh = _mesh(class_id)
	rig.add_child(hull)
	var shapes := Silhouette.shapes_of(Game.sim.defs, modules)
	var bounds := hull.get_aabb()
	for shape in shapes:
		var part := MeshInstance3D.new()
		part.mesh = _mesh(Silhouette.fitting_id(class_id, shape))
		part.transform = Silhouette.mount(class_id, shape)
		hull.add_child(part)
		bounds = bounds.merge(part.transform * part.get_aabb())
	var center: Vector3 = bounds.get_center()
	var extent: float = maxf(bounds.size.length(), 18.0)
	camera.fov = 38
	camera.position = center + Vector3(-extent * 0.72, extent * 0.28, extent * 0.95)
	camera.look_at(center)


func _mesh(id: String) -> Mesh:
	if not meshes.has(id):
		var packed: PackedScene = load("res://world/models/%s.glb" % id)
		var node := packed.instantiate()
		var parts: Array = node.find_children("*", "MeshInstance3D", true, false)
		var found: MeshInstance3D = parts[0]
		meshes[id] = found.mesh
		node.free()
	return meshes[id]


func _sky() -> void:
	var env := WorldEnvironment.new()
	var world_env := Environment.new()
	var sky := Sky.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://world/reach.gdshader")
	material.set_shader_parameter("nebula", SectorArt.texture("reach"))
	sky.sky_material = material
	world_env.background_mode = Environment.BG_SKY
	world_env.sky = sky
	world_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world_env.ambient_light_color = Color("6e84c4")
	world_env.ambient_light_energy = 0.55
	env.environment = world_env
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, -36, 0)
	sun.light_color = Color("ffe2c4")
	sun.light_energy = 2.4
	world.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(12, 150, 0)
	rim.light_color = Color("7eb6ff")
	rim.light_energy = 1.1
	world.add_child(rim)
	camera = Camera3D.new()
	camera.current = true
	world.add_child(camera)


func _process(delta: float) -> void:
	if rig == null or not visible:
		return
	rig.rotation.y += delta * 0.22
	rig.position.y = sin(Time.get_ticks_msec() * 0.001) * 1.4


func _fit() -> void:
	var screen := get_viewport().get_visible_rect().size
	if screen.x < 32:
		return
	viewport.size = Vector2i(mini(1600, int(screen.x)), mini(900, int(screen.y)))
	var root := get_node("hangar")
	root.get_node("brand").position = Vector2(28, 22)
	root.get_node("sub").position = Vector2(30, 56)
	root.get_node("back").position = Vector2(28, screen.y - 64)
	root.get_node("back").size = Vector2(120, 40)
	var roster: Control = root.get_node("roster")
	roster.position = Vector2(screen.x - 348, 24)
	roster.size = Vector2(324, screen.y - 48)
	var enter: Control = root.get_node("enter")
	enter.position = Vector2(screen.x * 0.5 - 280, screen.y - 214)
	enter.size = Vector2(520, 196)


func _shade(node: Control) -> void:
	var size := node.size
	var ink := Color(0.02, 0.03, 0.05, 0.55)
	node.draw_rect(Rect2(0, 0, size.x, 88), ink)
	node.draw_rect(Rect2(0, size.y - 210, size.x * 0.62, 210), Color(0.02, 0.03, 0.05, 0.42))
	node.draw_rect(Rect2(size.x - 360, 0, 360, size.y), Color(0.02, 0.03, 0.05, 0.28))


func _row_style(on: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("24301f") if on else Color("121820")
	box.border_color = Color("e7c56a") if on else Color("5c5344")
	box.set_border_width_all(2 if on else 1)
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box
