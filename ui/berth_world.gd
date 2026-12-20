class_name BerthWorld
extends Node3D

## The title and the keel yard share one Reach: a living Latch, traffic, and the three hulls.
const HULLS := ["vesper", "anvil", "kestrel"]

var camera: Camera3D
var clock := 0.0
var mode := "title"
var shown := "kestrel"
var hub: Node3D
var latch_half := Vector3.ZERO
var rings: Array = []
var lamps: Array = []
var gantry: Node3D
var pod: Node3D
var beacon: MeshInstance3D
var planet: MeshInstance3D
var debris: Array = []
var traffic: Node3D
var hulls: Dictionary = {}
var meshes := {}


func _ready() -> void:
	_sky()
	_planet()
	_debris()
	_traffic()
	_hub()
	for id in HULLS:
		hulls[id] = _make_hull(id)
	set_mode("title")


func set_mode(next: String) -> void:
	mode = next
	hub.visible = mode == "title" or mode == "keel"
	hub.position = Vector3.ZERO
	hub.scale = Vector3.ONE * 1.35
	if planet != null:
		planet.scale = Vector3.ONE
		if mode == "title":
			planet.position = Vector3(92, 28, -160)
		elif mode == "login":
			planet.scale = Vector3.ONE * 1.25
			planet.position = Vector3(2, -38, -58)
		elif mode == "hangar":
			planet.scale = Vector3.ONE * 0.95
			planet.position = Vector3(48, 10, -70)
		else:
			planet.position = Vector3(-78, 22, -120)
	if mode == "login":
		_stage_login()
	elif mode == "hangar":
		_stage_hangar()
	elif mode == "title":
		hub.position = Vector3(24, 6.4, 0)
		_moor_title()
		_refit(hulls.kestrel, _signature("kestrel"))
	elif mode == "select":
		var seats := {"vesper": -11.2, "anvil": 0.0, "kestrel": 11.2}
		for id in HULLS:
			_seat(id, Vector3(seats[id], 11.6, 0.0), 12.4, true)
			_refit(hulls[id], _signature(id))
		hub.position = Vector3(0, 36, -120)
		hub.scale = Vector3.ONE * 0.42
	else:
		for id in HULLS:
			_seat(id, Vector3.ZERO, 20.0, id == shown)
		hub.position = Vector3(46, 8, -68)
		hub.scale = Vector3.ONE * 0.48


func show_keel(class_id: String, modules: Array) -> void:
	shown = class_id
	set_mode("keel")
	_refit(hulls[class_id], modules)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	clock += delta
	var t := clock
	var show_rings := mode != "title"
	for spin in rings:
		spin.visible = show_rings
		if show_rings:
			spin.rotation.y = t * float(spin.get_meta("speed"))
	for lamp in lamps:
		var bulb: MeshInstance3D = lamp.node
		if not show_rings:
			bulb.visible = false
		else:
			var blink := sin(t * float(lamp.rate) + float(lamp.phase))
			bulb.visible = blink > -0.15
	var dress := mode != "title"
	if gantry != null:
		gantry.visible = dress
		gantry.rotation.y = sin(t * 0.33) * 0.75
		gantry.position.y = 2.4 + sin(t * 0.5) * 0.35
	if pod != null:
		pod.visible = dress
		var swing := t * 0.28
		pod.position = Vector3(cos(swing) * 24.0, 4.2 + sin(t * 0.9) * 1.6, sin(swing) * 24.0)
	if beacon != null:
		beacon.visible = dress
	if planet != null:
		planet.visible = mode != "select"
		planet.rotation.y = t * 0.05
	for chunk in debris:
		var ang := t * float(chunk.speed) + float(chunk.phase)
		var node: Node3D = chunk.node
		node.visible = mode == "keel"
		var reach := float(chunk.radius)
		node.position = Vector3(cos(ang) * reach, float(chunk.height) + sin(ang * 2.0) * 1.4, sin(ang) * reach - 8.0)
		node.rotation = Vector3(t * 0.4, ang, t * 0.2)
	if traffic != null:
		var lap := t * 0.22
		traffic.visible = mode == "keel" or mode == "hangar"
		if mode == "hangar":
			traffic.position = Vector3(-28.0, -6.0 + sin(t * 0.7) * 0.4, 10.0)
			traffic.rotation.y = 1.1
		elif mode == "select":
			traffic.visible = false
		else:
			traffic.position = Vector3(sin(lap) * 36.0, 8.0 + sin(t * 0.8) * 1.4, cos(lap) * 22.0 - 6.0)
			traffic.rotation.y = lap + PI * 0.5
	for id in HULLS:
		var entry: Dictionary = hulls[id]
		var root: Node3D = entry.root
		if not root.visible:
			continue
		var phase := float(entry.phase)
		if mode == "title" or mode == "login" or mode == "hangar":
			root.position = entry.base
			root.rotation = entry.moor
		else:
			root.position = entry.base + Vector3(0, sin(t * 0.65 + phase) * 0.55, 0)
			if mode == "select":
				root.rotation.y = 0.65 + sin(t * 0.45 + phase) * 0.22
			else:
				root.rotation.y = t * float(entry.spin) + phase
			root.rotation.z = sin(t * 0.4 + phase) * 0.05
		var glow: MeshInstance3D = entry.glow
		glow.scale = Vector3.ONE * (0.75 + sin(t * 6.0 + phase) * 0.18)
		var i := 0
		for light in entry.lights:
			var bulb: MeshInstance3D = light
			bulb.visible = sin(t * (2.4 + float(i) * 0.7) + phase) > -0.2
			i += 1
	_frame()


func _frame() -> void:
	var drift := sin(clock * 0.17) * 1.6
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	if mode == "title":
		var face := latch_half.z * hub.scale.z
		var sway := sin(clock * 0.1) * 2.5
		camera.fov = 44
		camera.position = Vector3(10.0 + sway, 15.5, face + 76.0)
		camera.look_at(Vector3(30.0, 7.6, 4.0))
	elif mode == "login":
		camera.fov = 50
		camera.position = Vector3(sin(clock * 0.08) * 0.5, 4.8, 30.0)
		camera.look_at(Vector3(0.0, -4.0, -6.0))
	elif mode == "hangar":
		camera.fov = 46
		camera.position = Vector3(sin(clock * 0.07) * 0.6, 2.4, 40.0)
		camera.look_at(Vector3(0.0, -2.0, -4.0))
	elif mode == "select":
		var view := get_viewport().get_visible_rect().size
		if view.y > view.x:
			camera.keep_aspect = Camera3D.KEEP_WIDTH
			camera.fov = 48
			camera.position = Vector3(drift * 0.3, 15.2, 42.0)
			camera.look_at(Vector3(0, 8.0, 0.0))
		else:
			camera.fov = 36
			camera.position = Vector3(drift * 0.4, 14.8, 41.0)
			camera.look_at(Vector3(0, 6.4, 0.0))
	else:
		camera.fov = 34
		camera.position = Vector3(-11.0 + drift * 0.25, 4.8, 16.0)
		camera.look_at(Vector3(0, 0.4, 0))


func _stage_login() -> void:
	_seat("vesper", Vector3(-14.0, -8.0, -4.0), 9.0, true)
	_seat("anvil", Vector3(16.0, -7.0, -8.0), 11.0, true)
	_seat("kestrel", Vector3(0.5, -5.6, 13.0), 15.0, true)
	hulls.vesper.moor = Vector3(0.15, 0.7, 0.05)
	hulls.anvil.moor = Vector3(0.1, -0.55, -0.04)
	hulls.kestrel.moor = Vector3(0.35, 0.15, 0.0)
	_refit(hulls.kestrel, _signature("kestrel"))
	_refit(hulls.vesper, _signature("vesper"))
	_refit(hulls.anvil, _signature("anvil"))


func _stage_hangar() -> void:
	_seat("kestrel", Vector3(-20.0, -2.0, 2.0), 22.0, true)
	_seat("vesper", Vector3(-12.0, -9.0, 10.0), 10.0, true)
	_seat("anvil", Vector3(22.0, -6.0, -2.0), 12.0, true)
	hulls.kestrel.moor = Vector3(0.2, 0.85, 0.08)
	hulls.vesper.moor = Vector3(0.25, 0.4, 0.0)
	hulls.anvil.moor = Vector3(0.12, -0.7, -0.05)
	_refit(hulls.kestrel, _signature("kestrel"))
	_refit(hulls.vesper, _signature("vesper"))
	_refit(hulls.anvil, _signature("anvil"))


func _moor_title() -> void:
	var face := latch_half.z * hub.scale.z
	var slips := {
		"vesper": Vector2(2.0, 6.2),
		"anvil": Vector2(18.0, 5.4),
		"kestrel": Vector2(34.0, 6.2),
	}
	var lengths := {"vesper": 20.0, "anvil": 23.0, "kestrel": 20.0}
	for id in HULLS:
		var slip: Vector2 = slips[id]
		_seat(id, Vector3.ZERO, float(lengths[id]), true)
		var hull: MeshInstance3D = hulls[id].hull
		var half_z := hull.mesh.get_aabb().size.z * absf(hull.scale.z) * 0.5
		hulls[id].base = hub.position + Vector3(slip.x, slip.y, face + half_z * 0.35)
		hulls[id].moor = Vector3.ZERO


func _seat(id: String, base: Vector3, length: float, visible: bool) -> void:
	var entry: Dictionary = hulls[id]
	var root: Node3D = entry.root
	root.visible = visible
	entry.base = base
	var hull: MeshInstance3D = entry.hull
	var longest := hull.mesh.get_aabb().size.length()
	var span := length / maxf(longest, 0.01)
	hull.scale = Vector3.ONE * span
	hull.position = -hull.mesh.get_aabb().get_center() * span


func _signature(id: String) -> Array:
	var yard: Array = Game.defs.ships[id].get("yard", [])
	if yard.is_empty():
		return []
	return [str(yard[0])]


func _refit(entry: Dictionary, modules: Array) -> void:
	var hull: MeshInstance3D = entry.hull
	for child in hull.get_children():
		if str(child.get_meta("kind", "")) == "part":
			child.queue_free()
	for shape in Silhouette.shapes_of(Game.defs, modules):
		var part := MeshInstance3D.new()
		part.mesh = _mesh(Silhouette.fitting_id(str(entry.id), shape))
		part.transform = Silhouette.mount(str(entry.id), shape)
		part.set_meta("kind", "part")
		hull.add_child(part)


func _make_hull(id: String) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var hull := MeshInstance3D.new()
	hull.mesh = _mesh(id)
	root.add_child(hull)
	var aabb := hull.mesh.get_aabb()
	var lights := _lights(hull, aabb)
	var glow := _nozzle(hull, aabb)
	root.visible = false
	return {
		"id": id,
		"root": root,
		"hull": hull,
		"lights": lights,
		"glow": glow,
		"base": Vector3.ZERO,
		"moor": Vector3.ZERO,
		"phase": float(HULLS.find(id)) * 2.1,
		"spin": 0.16 + float(HULLS.find(id)) * 0.05,
	}


func _lights(hull: MeshInstance3D, aabb: AABB) -> Array:
	var seats := [
		[Vector3(aabb.position.x + aabb.size.x * 0.82, aabb.size.y * 0.45, 0.0), Color("f4f7ff")],
		[Vector3(aabb.get_center().x, aabb.size.y * 0.35, -aabb.size.z * 0.42), Color("ff4a3a")],
		[Vector3(aabb.get_center().x, aabb.size.y * 0.35, aabb.size.z * 0.42), Color("3dff7a")],
	]
	var lights: Array = []
	var scale := clampf(aabb.size.length() * 0.012, 0.7, 2.2)
	for seat in seats:
		var bulb := SphereMesh.new()
		bulb.radius = 0.42
		bulb.height = 0.84
		bulb.radial_segments = 8
		bulb.rings = 4
		bulb.material = _emissive(seat[1])
		lights.append(_place(hull, bulb, seat[0], scale))
	return lights


func _nozzle(hull: MeshInstance3D, aabb: AABB) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.7
	mesh.height = 1.4
	mesh.radial_segments = 10
	mesh.material = _emissive(Color("ff9a45"))
	return _place(hull, mesh, Vector3(aabb.position.x + 0.4, aabb.get_center().y, 0.0), clampf(aabb.size.y * 0.18, 0.8, 2.4))


func _hub() -> void:
	hub = Node3D.new()
	add_child(hub)
	var body := _place(hub, _mesh("latch"), Vector3.ZERO, 1.0)
	body.position = -body.mesh.get_aabb().get_center()
	latch_half = body.mesh.get_aabb().size * 0.5
	var colors: Array[Color] = [Color("7ee7ff"), Color("ffd27a"), Color("ff6a4a")]
	var radii := [15.5, 22.4, 29.2]
	var speeds := [0.22, -0.14, 0.08]
	for i in 3:
		var spin := Node3D.new()
		hub.add_child(spin)
		spin.set_meta("speed", speeds[i])
		var mesh := TorusMesh.new()
		mesh.inner_radius = radii[i] - 0.45
		mesh.outer_radius = radii[i] + 0.45
		mesh.ring_segments = 48
		mesh.rings = 14
		var glow := _emissive(colors[i])
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.albedo_color.a = 0.9
		mesh.material = glow
		_place(spin, mesh, Vector3.ZERO, 1.0)
		rings.append(spin)
		for n in 6:
			var bulb := SphereMesh.new()
			bulb.radius = 0.55
			bulb.height = 1.1
			bulb.radial_segments = 8
			bulb.rings = 4
			bulb.material = _emissive(colors[i])
			var ang := TAU * float(n) / 6.0
			var lamp := _place(spin, bulb, Vector3(cos(ang) * radii[i], 1.1, sin(ang) * radii[i]), 1.0)
			lamps.append({"node": lamp, "phase": ang + float(i), "rate": 2.2 + float(n) * 0.2})
	gantry = Node3D.new()
	gantry.position = Vector3(22.4, 2.4, 0)
	hub.add_child(gantry)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("c5ced2")
	steel.metallic = 0.6
	steel.roughness = 0.32
	var arm := BoxMesh.new()
	arm.size = Vector3(11, 0.6, 0.6)
	arm.material = steel
	_place(gantry, arm, Vector3(5.5, 0, 0), 1.0)
	var claw := BoxMesh.new()
	claw.size = Vector3(0.8, 2.8, 0.8)
	claw.material = steel
	_place(gantry, claw, Vector3(11, -1.4, 0), 1.0)
	pod = Node3D.new()
	hub.add_child(pod)
	var pod_mesh := SphereMesh.new()
	pod_mesh.radius = 1.25
	pod_mesh.height = 2.5
	pod_mesh.radial_segments = 12
	pod_mesh.material = _emissive(Color("d7e6ff"))
	_place(pod, pod_mesh, Vector3.ZERO, 1.0)
	var beacon_mesh := SphereMesh.new()
	beacon_mesh.radius = 0.8
	beacon_mesh.height = 1.6
	beacon_mesh.material = _emissive(Color("ffd27a"))
	beacon = _place(hub, beacon_mesh, Vector3(0, body.mesh.get_aabb().size.y * 0.42, 0), 1.2)


func _planet() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 34.0
	sphere.height = 68.0
	sphere.radial_segments = 48
	sphere.rings = 32
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://world/planet.gdshader")
	surface.set_shader_parameter("surface_map", SectorArt.texture("cinder_surface"))
	surface.set_shader_parameter("sunlight", Vector3(0.4, 0.55, 0.7).normalized())
	surface.set_shader_parameter("atmosphere", Color("ff6329"))
	surface.set_shader_parameter("glow", Color("ff7018"))
	sphere.material = surface
	planet = _place(self, sphere, Vector3(-78, 22, -120), 1.0)


func _debris() -> void:
	var kinds := ["wreck_plate", "scrap", "shard"]
	for i in 8:
		var node := _place(self, _mesh(kinds[i % 3]), Vector3.ZERO, 0.35 + float(i % 3) * 0.12)
		debris.append({
			"node": node,
			"radius": 16.0 + float(i) * 3.4,
			"speed": 0.07 + float(i % 4) * 0.03,
			"phase": float(i) * 0.8,
			"height": 2.0 + float(i % 5) * 2.2,
		})


func _traffic() -> void:
	traffic = Node3D.new()
	add_child(traffic)
	var hull := _place(traffic, _mesh("fighter"), Vector3.ZERO, 1.0)
	var aabb := hull.mesh.get_aabb()
	var span := 7.0 / maxf(aabb.size.length(), 0.01)
	hull.scale = Vector3.ONE * span
	hull.position = -aabb.get_center() * span
	_nozzle(hull, aabb)


func _sky() -> void:
	var env := WorldEnvironment.new()
	var world_env := Environment.new()
	var sky := Sky.new()
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/reach.gdshader")
	material.set_shader_parameter("nebula", SectorArt.texture("reach"))
	sky.sky_material = material
	world_env.background_mode = Environment.BG_SKY
	world_env.sky = sky
	world_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world_env.ambient_light_color = Color("8ea4d4")
	world_env.ambient_light_energy = 0.62
	env.environment = world_env
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -48, 0)
	sun.light_color = Color("ffe6cc")
	sun.light_energy = 2.6
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(18, 140, 0)
	rim.light_color = Color("7eb6ff")
	rim.light_energy = 1.15
	add_child(rim)
	camera = Camera3D.new()
	camera.current = true
	add_child(camera)


func _mesh(id: String) -> Mesh:
	if not meshes.has(id):
		var packed: PackedScene = load("res://world/models/%s.glb" % id)
		var node := packed.instantiate()
		var parts: Array = node.find_children("*", "MeshInstance3D", true, false)
		var found: MeshInstance3D = parts[0]
		meshes[id] = found.mesh
		node.free()
	return meshes[id]


func _place(parent: Node3D, mesh: Mesh, pos: Vector3, factor: float) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.position = pos
	obj.scale = Vector3.ONE * factor
	parent.add_child(obj)
	return obj


func _emissive(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.6
	return mat
