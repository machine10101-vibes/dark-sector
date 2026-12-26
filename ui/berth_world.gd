class_name BerthWorld
extends Node3D

## The title and the keel yard share one Reach: a living Latch, traffic, and the three hulls.
const HULLS := ["vesper", "anvil", "kestrel"]

var camera: Camera3D
var survey := preload("res://world/flight_camera.gd").new()
var stars := preload("res://world/stellar_field.gd").new()
var sky_mat := ShaderMaterial.new()
var survey_zoom := Game.MIN_ZOOM
var clock := 0.0
var mode := "title"
var shown := "kestrel"
var featured := "kestrel"
var berths := Rect2(0.,.14,1.,.40)
var hub: Node3D
var finish := preload("res://world/ship_finish.gd").new()
var rings: Array = []
var lamps: Array = []
var gantry: Node3D
var pod: Node3D
var beacon: MeshInstance3D
var planet: MeshInstance3D
var title_ring: MeshInstance3D
var debris: Array = []
var traffic: Node3D
var hulls: Dictionary = {}
var meshes := {}


func _ready() -> void:
	_sky()
	title_ring = SectorArt.orbit_band(Vector3(-.23, 1., .34), Vector3(-.86, .52, -.47), true)
	title_ring.scale = Vector3.ONE * 34.
	add_child(title_ring)
	planet = SectorArt.globe(34.0)
	add_child(planet)
	_debris()
	_traffic()
	_hub()
	for id in HULLS:
		hulls[id] = _make_hull(id)
	set_mode("title")


func set_mode(next: String) -> void:
	if mode == "galaxy":
		camera.make_current()
		stars.hide()
		sky_mat.set_shader_parameter("lift",0.)
	mode = next
	if mode == "galaxy":
		survey.make_current()
		survey.yaw = 0.
		survey.pitch = survey.PITCH
		survey.disk_tilt = 0.
		survey_zoom = Game.MIN_ZOOM
		survey.preview(.29,0.)
		return
	hub.visible = mode == "title" or mode == "keel"
	hub.position = Vector3.ZERO
	hub.rotation = Vector3.ZERO
	hub.scale = Vector3.ONE * 1.35
	if planet != null:
		planet.scale = Vector3.ONE
		SectorArt.light_globe(planet, "vellum" if mode == "login" else "cinder", Vector3(-.86, .52, -.47))
		title_ring.visible = mode == "title"
		if title_ring.visible:
			SectorArt.cast_rings(planet, title_ring)
		if mode == "title":
			planet.position = Vector3(56, 28, -88)
			title_ring.position = planet.position
		elif mode == "login":
			planet.scale = Vector3.ONE * 1.25
			planet.position = Vector3(2, -67, -58)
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
		feature(featured)
		for id in HULLS:
			_refit(hulls[id], _signature(id))
	elif mode == "select":
		for i in HULLS.size():
			var id: String = HULLS[i]
			_seat(id, Vector3((i-1)*15., 11.6, 0.0), 13., true)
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
	if mode == "galaxy":
		survey.preview(survey_zoom,delta)
		stars.sync(survey,sky_mat,false)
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
		planet.rotation.y = t * 0.012
		planet.material_override.set_shader_parameter("weather", sin(t * .012) * .14)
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
			root.position = entry.base + Vector3(0, .24 * sin(.46 * t + phase), 0)
			root.rotation = entry.moor + Vector3(.028 * sin(.32 * t + phase), 0, 0)
		else:
			root.position = entry.base + Vector3(0, sin(t * 0.65 + phase) * 0.55, 0)
			if mode == "select":
				root.rotation = Vector3(.36, .53 + sin(t * .36 + phase) * .21, .1)
			else:
				root.rotation.y = t * float(entry.spin) + phase
			root.rotation.z = sin(t * 0.4 + phase) * 0.05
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
		var aspect := get_viewport().get_visible_rect().size.aspect()
		hub.visible = aspect >= 1.15
		camera.fov = 40
		camera.position = Vector3(drift * .4, 0, 40)
		if aspect < 1.15:
			camera.position = Vector3(11, -8 / aspect, 40.0 / aspect)
			camera.look_at(Vector3(11, -8 / aspect, 0))
		else:
			camera.position.z = maxf(40, 65 / aspect)
			camera.look_at(Vector3(11.0 - maxf(aspect, 1.62) * 5.5, 0, 0))
	elif mode == "login":
		camera.fov = 50
		camera.position = Vector3(sin(clock * 0.08) * 0.5, 4.8, 30.0)
		camera.look_at(Vector3(0.0, -4.0, -6.0))
	elif mode == "hangar":
		camera.fov = 46
		camera.position = Vector3(sin(clock * 0.07) * 0.6, 2.4, 40.0)
		camera.look_at(Vector3(0.0, -2.0, -4.0))
	elif mode == "select":
		# Keep each animated model centered inside its tappable berth.
		var aspect := get_viewport().get_visible_rect().size.aspect()
		var center := berths.get_center()
		var width := 45./berths.size.x
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.fov = 36.
		var distance := width / (2.*tan(deg_to_rad(camera.fov*.5)))
		camera.rotation = Vector3.ZERO
		camera.position = Vector3((.5-center.x)*width,11.6+(center.y-.5)*width/aspect,distance)
	else:
		camera.fov = 34
		camera.position = Vector3(-11.0 + drift * 0.25, 4.8, 16.0)
		camera.look_at(Vector3(0, 0.4, 0))


func _stage_login() -> void:
	_seat("vesper", Vector3(-21.0, -5.0, -4.0), 10.0, true)
	_seat("anvil", Vector3(23.5, -3.0, -8.0), 9.5, true)
	_seat("kestrel", Vector3(0.5, -7.0, 9.0), 10.5, true)
	hulls.vesper.moor = Vector3(.34, .7, .24)
	hulls.anvil.moor = Vector3(-.34, 2.63, -.12)
	hulls.kestrel.moor = Vector3(.18, .56, .14)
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


func feature(id: String) -> void:
	featured = id
	preview_hull(id)


## Previewing a pilot's ship must not change the title screen's duel selection.
func preview_hull(id: String) -> void:
	var escorts := HULLS.duplicate()
	escorts.erase(id)
	hub.position = Vector3(7, 20, -55)
	hub.scale = Vector3.ONE * .26
	hub.rotation = Vector3(.35, .3, .16)
	_seat(id, Vector3(11, 1.25, 0), 24.5 if id != "anvil" else 19.0, true)
	_seat(escorts[0], Vector3(8.5, -11.0, -20), 9.0, true)
	_seat(escorts[1], Vector3(25, -13, -35), 8.5, true)
	hulls[id].moor = Vector3(.48, .48, .27)
	hulls[escorts[0]].moor = Vector3(.39, .57, .18)
	hulls[escorts[1]].moor = Vector3(.5, .56, .22)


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
		finish.plate(part, finish.AMBER if shape in ["coil", "lance", "sponson"] else finish.ICE, 1.6)
		part.transform = Silhouette.mount(str(entry.id), shape)
		part.set_meta("kind", "part")
		hull.add_child(part)


func _make_hull(id: String) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var hull := MeshInstance3D.new()
	hull.mesh = _mesh(id)
	finish.plate(hull)
	root.add_child(hull)
	var aabb := hull.mesh.get_aabb()
	var lights := _lights(hull, aabb)
	var drives := Node3D.new()
	hull.add_child(drives)
	for jet in Silhouette.exhaust_seats(id, []):
		var tint := finish.AMBER if Silhouette.warm_jet(id, jet) else finish.ICE
		var at := Vector3(jet[0] - .6, 0, jet[1])
		finish.corona(hull, at, jet[2] * 9.0, tint)
		var plume := CylinderMesh.new()
		plume.top_radius = 0
		plume.bottom_radius = jet[2] * .74
		plume.radial_segments = 12
		var flame := ShaderMaterial.new()
		flame.shader = preload("res://world/exhaust.gdshader")
		flame.set_shader_parameter("tint", tint)
		plume.material = flame
		var tail := _place(drives, plume, at + Vector3.LEFT * jet[2] * 2.4, 1.0)
		tail.scale.y = jet[2] * 2.4
		tail.rotation.z = PI * .5
	root.visible = false
	return {
		"id": id,
		"root": root,
		"hull": hull,
		"lights": lights,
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
	finish.plate(body, finish.ICE, 2.6)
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
		mesh.ring_segments = 10
		mesh.rings = 96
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


func _debris() -> void:
	var kinds := ["wreck_plate", "scrap", "shard"]
	for i in 8:
		var node := _place(self, _mesh(kinds[i % 3]), Vector3.ZERO, 0.35 + float(i % 3) * 0.12)
		finish.plate(node, finish.AMBER, 2.0)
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
	finish.plate(hull, finish.ICE, 1.75)
	var aabb := hull.mesh.get_aabb()
	var span := 7.0 / maxf(aabb.size.length(), 0.01)
	hull.scale = Vector3.ONE * span
	hull.position = -aabb.get_center() * span
	_nozzle(hull, aabb)


func _sky() -> void:
	var env := WorldEnvironment.new()
	var world_env := Environment.new()
	var sky := Sky.new()
	sky_mat.shader = preload("res://world/reach.gdshader")
	sky_mat.set_shader_parameter("vapor", SectorArt.vapor())
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.sky_material = sky_mat
	world_env.background_mode = Environment.BG_SKY
	world_env.sky = sky
	world_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world_env.ambient_light_color = Color("8ea4d4")
	world_env.ambient_light_energy = 0.31
	env.environment = world_env
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, 112, 0)
	sun.light_color = Color("ffce98")
	sun.light_energy = 1.85
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 100.0
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-12, -48, 0)
	rim.light_color = Color("7eb6ff")
	rim.light_energy = 1.15
	add_child(rim)
	# The survey eye sees only the field, with the berth still in place.
	stars.layers = 2
	stars.hide()
	add_child(stars)
	survey.cull_mask = 2
	add_child(survey)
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
