extends Node3D

## Real geometry in metres. The simulation still owns motion, inventory and damage.
const Eye := preload("res://world/flight_camera.gd")
const MothershipModel := preload("res://world/mothership_model.gd")
const LATCH_SCALE := 3.25
const LATCH_Y := -36.0
const DOCK_ANGLES := {"sentinel": 140, "claim_core": 3, "dome": 252}
var meshes := {}
var targets: Array = []
var planets := {}
var docks := {}
var fleet := {}
var fields := {}
var distant: MultiMesh
var moon: Node3D
var debris := []
var station: MeshInstance3D
var city: Node3D
var soot := StandardMaterial3D.new()
var signal_lamp := StandardMaterial3D.new()
var lichen_glow := StandardMaterial3D.new()
var kiln_glow := StandardMaterial3D.new()
var newt_glow := StandardMaterial3D.new()
var plume := CylinderMesh.new()
var muzzle := SphereMesh.new()
var flames := {}


func _ready() -> void:
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://world/reach.gdshader")
	sky_mat.set_shader_parameter("nebula", SectorArt.texture("reach"))
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("adbce2")
	env.ambient_light_energy = 0.39
	var space := WorldEnvironment.new()
	space.environment = env
	add_child(space)
	_light(Vector3(-42, -38, 0), Color("fff1df"), 1.05, true)
	_light(Vector3(-20, 145, 0), Color("83b4ff"), 0.66)
	soot.albedo_color = Color("514652")
	signal_lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	signal_lamp.albedo_color = Color("ff3c21")
	plume.top_radius = 0.0
	plume.bottom_radius = 1.0
	plume.radial_segments = 12
	muzzle.radius = 1.15
	muzzle.height = 2.3
	muzzle.radial_segments = 10
	for warm in [true, false]:
		var flame := ShaderMaterial.new()
		flame.shader = preload("res://world/exhaust.gdshader")
		flame.set_shader_parameter("tint", Color("ff823c") if warm else Color("47caff"))
		flames[warm] = flame


func _light(angles: Vector3, color: Color, power: float, shadows := false) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = angles
	lamp.light_color = color
	lamp.light_energy = power
	lamp.shadow_enabled = shadows
	lamp.directional_shadow_max_distance = 640
	add_child(lamp)


func model(id: String) -> Mesh:
	if not meshes.has(id):
		var packed: PackedScene = load("res://world/models/" + id + ".glb")
		var assembly := packed.instantiate()
		var part := assembly.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		meshes[id] = part.mesh
		assembly.free()
	return meshes[id]


func _instance(parent: Node3D, mesh: Mesh, pos := Vector3.ZERO, factor := 1.0) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.position = pos
	obj.scale = Vector3.ONE * factor
	parent.add_child(obj)
	return obj


func _target(pos: Vector2, center: Vector3, radius: float, height: float) -> void:
	targets.append({"pos": pos, "center": center, "extent": Vector3(radius, height, radius)})


func build(sim) -> void:
	for body in sim.planets:
		var globe := _planet(str(body.id), float(body.radius), body.pos, str(body.get("style", "")))
		planets[body.id] = globe
		if body.moon:
			var sat := _planet("moon", maxf(48.0, float(body.radius) * 0.16), body.pos)
			if str(body.id) == "mire":
				moon = sat
			else:
				sat.position = globe.position + Vector3(float(body.radius) * 1.35, float(body.radius) * 0.08, 0.0)
		if body.ring:
			var rings := PlaneMesh.new()
			rings.size = Vector2.ONE * body.radius * 4
			var ice := StandardMaterial3D.new()
			ice.albedo_texture = SectorArt.texture("rings")
			ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			ice.cull_mode = BaseMaterial3D.CULL_DISABLED
			rings.material = ice
			var band := _instance(globe, rings)
			band.rotation = Vector3(-0.24, 0, 0.28)
		if body.junk:
			for i in 6:
				var chunk := _instance(self, model(BodyRender.DEBRIS[i % 3]), globe.position, 0.72)
				debris.append({"obj": chunk, "body": body, "index": i})
	var sun := Sprite3D.new()
	sun.texture = SectorArt.texture("ash_lamp")
	sun.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sun.pixel_size = sim.defs.system.star.radius * 3.32 / sun.texture.get_width()
	add_child(sun)
	station = _instance(self, model("latch"), Eye.world(sim.pocket_pos, LATCH_Y), LATCH_SCALE)
	_raise_city(sim)
	for id in DOCK_ANGLES:
		var center := Vector2.from_angle(-deg_to_rad(DOCK_ANGLES[id])) * 22.5
		docks[id] = _instance(station, model(id), Eye.world(center), 1.13)
	docks.kale = _instance(docks.dome, model("ember_kale"), Vector3(-1.8, 4.2, 0.8), 0.42)
	docks.hen = _instance(docks.dome, model("ash_hen"), Vector3(1.8, 4.2, 1), 0.52)
	docks.lichen = _instance(docks.dome, model("ember_kale"), Vector3(-1.1, 4.2, -1.5), 0.34)
	docks.moth = _instance(docks.dome, model("ash_hen"), Vector3(0.2, 5.6, -0.4), 0.22)
	docks.kiln = _instance(docks.dome, model("ember_kale"), Vector3(0.2, 4.2, -1.6), 0.34)
	docks.newt = _instance(docks.dome, model("ash_hen"), Vector3(1.4, 5.5, -0.2), 0.2)
	var ward_mesh := SphereMesh.new()
	docks.ward = _instance(docks.dome, ward_mesh, Vector3(0, 6.4, 0), 0.28)
	lichen_glow.albedo_color = Color("d7b4ff")
	kiln_glow.albedo_color = Color("ffb060")
	newt_glow.albedo_color = Color("e07a3a")
	ward_mesh.material = lichen_glow
	var beacon := SphereMesh.new()
	beacon.material = signal_lamp
	_instance(station, beacon, Vector3(0, 25, 0), 0.75)
	# Distant rocks share one draw call; only nearby nodes need individual deposits.
	var dots := MultiMeshInstance3D.new()
	distant = MultiMesh.new()
	distant.transform_format = MultiMesh.TRANSFORM_3D
	distant.use_colors = true
	distant.mesh = _rock("rock_0", 10)
	dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dots.multimesh = distant
	add_child(dots)


func _raise_city(sim) -> void:
	var spec: Dictionary = sim.defs.system.get("city", {})
	if spec.is_empty():
		return
	city = Node3D.new()
	city.position = Eye.world(sim.city_pos, -48.0)
	add_child(city)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("9aa098")
	steel.metallic = 0.72
	steel.roughness = 0.38
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("3a403f")
	dark.metallic = 0.55
	dark.roughness = 0.5
	var warm := StandardMaterial3D.new()
	warm.albedo_color = Color("e7b15a")
	warm.emission_enabled = true
	warm.emission = Color("e7b15a")
	warm.emission_energy_multiplier = 2.4
	var deck_mesh := CylinderMesh.new()
	deck_mesh.top_radius = 560.0
	deck_mesh.bottom_radius = 620.0
	deck_mesh.height = 36.0
	deck_mesh.material = steel
	_instance(city, deck_mesh, Vector3(0, 24, 0))
	var ring := TorusMesh.new()
	ring.inner_radius = 470.0
	ring.outer_radius = 640.0
	ring.material = dark
	var halo := _instance(city, ring, Vector3(0, 46, 0))
	halo.rotation.x = PI * 0.5
	var spire_mesh := CylinderMesh.new()
	spire_mesh.top_radius = 16.0
	spire_mesh.bottom_radius = 54.0
	spire_mesh.height = 420.0
	spire_mesh.material = steel
	_instance(city, spire_mesh, Vector3(0, 250, 0))
	var lamp := SphereMesh.new()
	lamp.radius = 22.0
	lamp.height = 44.0
	lamp.material = warm
	_instance(city, lamp, Vector3(0, 470, 0))
	for i in 14:
		var tower := BoxMesh.new()
		var tall := 110.0 + float(i % 5) * 38.0
		tower.size = Vector3(42, tall, 42)
		tower.material = steel if i % 2 == 0 else dark
		var ang := TAU * float(i) / 14.0
		_instance(city, tower, Vector3(cos(ang) * 500.0, 40.0 + tall * 0.5, sin(ang) * 500.0))
		var window := BoxMesh.new()
		window.size = Vector3(8, 18, 8)
		window.material = warm
		_instance(city, window, Vector3(cos(ang) * 500.0, 70.0 + float(i % 3) * 24.0, sin(ang) * 500.0))


func _planet(id: String, radius: float, pos: Vector2, style: String = "") -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2
	sphere.radial_segments = 96
	sphere.rings = 64
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://world/planet.gdshader")
	var look := style if style != "" else id
	if look not in ["cinder", "mire", "vellum", "moon"]:
		look = "cinder"
	surface.set_shader_parameter("surface_map", SectorArt.texture(look + "_surface"))
	surface.set_shader_parameter("sunlight", Eye.world(-pos.normalized(), 0.52).normalized())
	var colors := {"cinder": "ff6329", "mire": "49eac1", "vellum": "53b8ff", "moon": "556887"}
	surface.set_shader_parameter("atmosphere", Color(colors[look]))
	surface.set_shader_parameter("glow", Color("ff7018") if look == "cinder" else Color("ffcb77"))
	sphere.material = surface
	return _instance(self, sphere, Eye.world(pos))


func _homestead(sim) -> void:
	var claim: Dictionary = sim.claim
	docks.claim_core.visible = claim.get("core", false)
	docks.sentinel.visible = claim.get("defense", {}).get("online", false)
	docks.dome.visible = claim.get("dome", false)
	var crop: Dictionary = claim.get("crop", {})
	docks.kale.visible = crop.get("id", "") != ""
	docks.kale.scale = Vector3.ONE * (0.52 if crop.get("ready", false) else 0.29)
	var animal: Dictionary = claim.get("animal", {})
	docks.hen.visible = animal.get("id", "") != ""
	var shade: Dictionary = claim.get("shade", {})
	docks.lichen.visible = shade.get("id", "") != ""
	docks.lichen.scale = Vector3.ONE * (0.46 if shade.get("ready", false) else 0.24)
	var moth: Dictionary = claim.get("moth", {})
	docks.moth.visible = moth.get("id", "") != ""
	var kiln: Dictionary = claim.get("kiln", {})
	docks.kiln.visible = kiln.get("id", "") != ""
	docks.kiln.scale = Vector3.ONE * (0.46 if kiln.get("ready", false) else 0.24)
	var newt: Dictionary = claim.get("newt", {})
	docks.newt.visible = newt.get("id", "") != ""
	docks.ward.visible = bool(claim.get("defense", {}).get("ward", false))
	for key in docks:
		var cold: bool = claim.get("frozen", false) or (key == "hen" and not animal.get("alive", false)) or (key == "moth" and not moth.get("alive", false)) or (key == "newt" and not newt.get("alive", false))
		docks[key].material_override = soot if cold else null
	if docks.lichen.visible and not claim.get("frozen", false):
		docks.lichen.material_override = lichen_glow
	if docks.kiln.visible and not claim.get("frozen", false):
		docks.kiln.material_override = kiln_glow
	if docks.newt.visible and bool(newt.get("alive", false)) and not claim.get("frozen", false):
		docks.newt.material_override = newt_glow
	signal_lamp.albedo_color = Color("ff3c21") if sin(sim.time * 4) > 0.4 else Color("672018")


func _hit_wave(entry: Dictionary, unit: Dictionary, radius: float) -> void:
	var age := float(Game.sim.time) - float(unit.get("hit_time", -1.0))
	var obj: Node3D = entry.obj
	if age >= 0.32:
		if entry.has("wave"):
			for part in entry.parts:
				part.material_overlay = null
			entry.erase("wave")
		return
	# A single world-space wave follows all sections, including modular boss hulls.
	if not entry.has("wave"):
		var wave := ShaderMaterial.new()
		wave.shader = preload("res://world/hull_hit.gdshader")
		entry.wave = wave
		if not entry.has("parts"):
			entry.parts = obj.find_children("*", "MeshInstance3D", true, false)
			if obj is MeshInstance3D:
				entry.parts.append(obj)
		for part in entry.parts:
			part.material_overlay = wave
	var life := 1.0 - age / 0.32
	var side := Vector2.from_angle(unit.hit_angle)
	entry.wave.set_shader_parameter("impact", obj.position + Eye.world(side * radius))
	entry.wave.set_shader_parameter("radius", radius)
	entry.wave.set_shader_parameter("life", life)
	obj.rotation.z += sin(unit.hit_angle - unit.rot) * sin(age * 22) * life * 0.16


func _ship(key: String, hull: String, unit: Dictionary, shapes: Array, wreck := false) -> void:
	if unit.has("boss_rank"):
		var center := Eye.world(unit.pos)
		var radius := float(unit.radius)
		_target(unit.pos, center, radius, radius * 0.32)
		# At chart scale the numbered contact replaces dozens of small parts.
		if Game.sim.player.pos.distance_to(unit.pos) > 3600.0 or Game.zoom < 0.08:
			return
		if not fleet.has(key):
			var ship := MothershipModel.new()
			var rank := int(unit.boss_rank)
			ship.build(self, rank, Color(Game.sim.defs.system.bosses[rank - 1].color), wreck)
			add_child(ship)
			fleet[key] = {"obj": ship}
		var capital: MothershipModel = fleet[key].obj
		capital.show()
		capital.sync(unit, Game.sim.time, wreck)
		if not wreck:
			_hit_wave(fleet[key], unit, radius)
		return
	if not fleet.has(key) or fleet[key].hull != hull or fleet[key].shapes != shapes:
		if fleet.has(key):
			fleet[key].obj.hide()
			fleet[key].obj.queue_free()
		var ship := _instance(self, model(hull))
		for shape in shapes:
			var part := _instance(ship, model(Silhouette.fitting_id(hull, shape)))
			part.transform = Silhouette.mount(hull, shape)
		var jets := Node3D.new()
		ship.add_child(jets)
		for jet in Silhouette.exhaust_seats(hull, shapes):
			# Pulse around the nozzle, not the ship pivot.
			var seat := Node3D.new()
			seat.position = Vector3(jet[0], 0, jet[1])
			jets.add_child(seat)
			var tail := _instance(seat, plume, Vector3(-jet[2] * 3.0, 0, 0))
			tail.rotation.z = PI / 2
			tail.scale = Vector3(1, 3, 1) * float(jet[2])
			tail.material_override = flames[Silhouette.warm_jet(hull, jet)]
			tail.set_meta("rest", tail.scale)
		fleet[key] = {"obj": ship, "hull": hull, "shapes": shapes, "jets": jets}
	var entry: Dictionary = fleet[key]
	var obj: MeshInstance3D = entry.obj
	obj.visible = true
	var facing := float(unit.get("rot", deg_to_rad(key.hash() % 360)))
	var kick := float(unit.get("recoil", 0.0)) * 2.4
	obj.position = Eye.world(unit.pos - Vector2.from_angle(facing) * kick)
	obj.rotation.y = -facing
	var spool := float(unit.get("spool", 1.0 if unit.get("thrusting", false) else 0.0))
	entry.jets.visible = spool > 0.05
	if entry.jets.visible:
		for seat in entry.jets.get_children():
			seat.scale.x = 1.0 + 0.045 * sin(Game.sim.time * 32)
			var tail := seat.get_child(0) as MeshInstance3D
			if tail != null and tail.has_meta("rest"):
				tail.scale = tail.get_meta("rest") * clampf(spool, 0.2, 1.0)
	if wreck:
		obj.rotation.z = 0.48
		obj.scale = Vector3.ONE * 0.7
		obj.material_override = soot
	else:
		obj.rotation.z = float(unit.get("bank", 0.0))
		obj.scale = Vector3.ONE
		obj.material_override = null
	var size := obj.mesh.get_aabb().size * obj.scale
	var radius := maxf(size.x, size.z) * 0.44
	if not wreck:
		_hit_wave(entry, unit, radius)
	_target(unit.pos, obj.position, radius, maxf(4, size.y * 0.55))


func sync(sim, cam: Eye) -> void:
	targets.clear()
	for body in sim.planets:
		var globe: MeshInstance3D = planets[body.id]
		globe.rotation.y = sim.time * body.spin * 0.16
		# The simulated flight plane passes through each planet. Never bury
		# the keel (or the eye) inside an opaque globe during a flyby.
		var nearest := Geometry3D.get_closest_point_to_segment(globe.position, cam.global_position, Eye.world(sim.player.pos))
		globe.visible = nearest.distance_to(globe.position) > body.radius
		if globe.visible:
			_target(body.pos, globe.position, body.radius, body.radius)
		if body.moon and str(body.id) == "mire" and moon != null:
			moon.position = globe.position + Eye.world(Vector2.from_angle(sim.time * 0.35 + 0.6) * (body.radius * 1.35), body.radius * 0.08)
	for piece in debris:
		var angle: float = piece.index * 1.05 + piece.body.angle + sim.time * piece.body.spin * 0.32
		var radius: float = piece.body.radius * 1.16 + 40.0 + piece.index * 18.0
		piece.obj.position = Eye.world(piece.body.pos + Vector2.from_angle(angle) * radius, sin(angle) * 14)
		piece.obj.rotation.y = angle * 2
	_homestead(sim)
	_target(sim.pocket_pos, station.position, SectorSim.LATCH_RADIUS, 22)
	if city != null:
		_target(sim.city_pos, city.position, float(sim.defs.system.city.radius), 220.0)
	_target(sim.pocket_pos, station.position + Vector3.UP * 36, 22, 45)
	var sun_r: float = sim.defs.system.star.radius
	_target(Vector2.ZERO, Vector3.ZERO, sun_r, sun_r)
	for entry in fleet.values():
		entry.obj.hide()
	for actor in sim.actors + [sim.player]:
		if actor.alive:
			_ship(actor.id, Silhouette.hull_of(actor), actor, Silhouette.shapes_of(sim.defs, actor.modules))
	for item in sim.craft:
		if item.state not in ["docked", "lost"]:
			_ship(item.uid, item.def_id, item, [])
	for wreck in sim.wrecks:
		_ship(wreck.id, Silhouette.hull_of(wreck), wreck, [], true)
	_sync_fields(sim, cam)


static func field_center(node: Dictionary) -> Vector3:
	var depth := float(node.size) * (1.0 + (int(node.seed) % 81) * 0.01) if node.kind == "meteor" else 0.0
	return Eye.world(node.pos, -depth)


func _sync_fields(sim, cam: Eye) -> void:
	if distant.instance_count < sim.nodes.size():
		distant.instance_count = sim.nodes.size() + 32
	var count := 0
	var close := {}
	var eye := cam.global_position
	var keel := Eye.world(sim.player.pos)
	var chart := Game.zoom < 0.28 or cam.mode == "tactical"
	var viewport := get_viewport().get_visible_rect()
	for node in sim.nodes:
		var size := float(node.size)
		var rock: bool = node.kind == "meteor"
		var pos := field_center(node)
		var distance := eye.distance_to(pos)
		if cam.is_position_behind(pos) or (not chart and distance > 3200):
			continue
		var screen := cam.unproject_position(pos)
		var margin := 1.8 * size * viewport.size.y / maxf(distance, 1)
		if not viewport.grow(margin).has_point(screen):
			continue
		if distance < size * 55 and Geometry3D.get_closest_point_to_segment(pos, eye, keel).distance_to(pos) < size * 0.92:
			# Keep the keel visible when the eye swings past a foreground rock.
			if pos.distance_to(keel) > size or distance < size:
				continue
		_target(node.pos, pos, size, size if rock else size * 0.4)
		if distance > size * 34:
			var tint := Color("645969")
			if PlasmaHarvest.remaining(node) > 0:
				tint = Color("cccbdc").lerp(Color(sim.defs.harvest.materials[node.material].vein), 0.28)
			if not chart:
				tint = tint.darkened(0.82 * smoothstep(650, 3200, distance))
			var basis := Basis(Vector3.UP, node.rot).scaled(Vector3.ONE * size)
			distant.set_instance_transform(count, Transform3D(basis, pos))
			distant.set_instance_color(count, tint)
			count += 1
			continue
		close[node.id] = true
		if not fields.has(node.id):
			fields[node.id] = _body(node)
		var obj: MeshInstance3D = fields[node.id]
		obj.position = pos
		obj.rotation.y = -(node.rot + sim.time * node.spin)
		obj.material_override = soot if PlasmaHarvest.remaining(node) == 0 else null
		for deposit in obj.get_children():
			var cluster: Dictionary = deposit.get_meta("cluster")
			var units: float = node.loads.get(cluster.mat, 0) - cluster.threshold
			deposit.visible = units > 0
			if deposit.visible:
				deposit.scale = Vector3.ONE * cluster.width * 0.092 * sqrt(minf(1, units / cluster.units))
		if sim.gather.get("active", false) and node.id == sim.gather.target:
			obj.position.y += sin(sim.time * 48) * (0.7 + sim.gather.progress * 2.4)
	distant.visible_instance_count = count
	for key in fields.keys():
		if not close.has(key):
			fields[key].queue_free()
			fields.erase(key)


func _body(node: Dictionary) -> MeshInstance3D:
	var size := float(node.size)
	if node.kind == "derelict":
		var hulk := _instance(self, model(node.class_id), Vector3.ZERO, size / 34.0)
		hulk.rotation.z = 0.52
		return hulk
	var id: String = node.visual.image
	if node.kind == "wreckage":
		var piece := model(id)
		return _instance(self, piece, Vector3.ZERO, size * 2 / piece.get_aabb().size.x)
	if not meshes.has(id):
		meshes[id] = _rock(id)
	var obj := _instance(self, meshes[id], Vector3.ZERO, size)
	for cluster in node.visual.ore:
		var offset: Vector2 = cluster.pos / size
		var height := sqrt(1.0 - offset.length_squared()) * 0.78
		var deposit := _instance(obj, model(cluster.mat), Eye.world(offset, height))
		deposit.rotation.y = cluster.rot
		deposit.set_meta("cluster", cluster.merged({"width": cluster.width / size}, true))
	return obj


func _rock(id: String, segments := 32) -> Mesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1
	sphere.height = 2
	sphere.radial_segments = segments
	sphere.rings = segments * 2 / 3
	var arrays := sphere.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var noise := FastNoiseLite.new()
	noise.seed = id.hash()
	noise.frequency = 1.85
	for i in points.size():
		points[i] *= 0.89 + 0.32 * noise.get_noise_3dv(points[i])
	arrays[Mesh.ARRAY_VERTEX] = points
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://world/rock.gdshader")
	stone.set_shader_parameter("relief", SectorArt.texture(id))
	stone.set_shader_parameter("distant", segments < 32)
	result.surface_set_material(0, stone)
	return result
