extends Node3D

## Real geometry in metres. The simulation still owns motion, inventory and damage.
const DeckGun := preload("res://world/deck_gun.gd")
var battery_active := false
var battery_aim := INF
var battery_charge := 0.
const Eye := preload("res://world/flight_camera.gd")
const LATCH_SCALE := 3.25
const LATCH_Y := -36.0
const DOCK_ANGLES := {"sentinel": 140, "claim_core": 3, "dome": 252}
var meshes := {}
var finish := preload("res://world/ship_finish.gd").new()
var minerals := {}
var cutters := {}
var targets: Array = []
var planets := {}
var docks := {}
var fleet := {}
var fields := {}
var distant: MultiMesh
var moon: Node3D
var sun: MeshInstance3D
var debris := []
var station: MeshInstance3D
var city: Node3D
var soot := StandardMaterial3D.new()
var signal_lamp := StandardMaterial3D.new()
var plume := CylinderMesh.new()
var muzzle := SphereMesh.new()
var muzzle_mat := StandardMaterial3D.new()
var flames := {}
var hub_rings: Array = []
var hub_lamps: Array = []
var hub_gantry: Node3D
var hub_pod: Node3D
var city_spin: Node3D
var city_inner: Node3D
var city_windows: Array = []
var city_tram: Node3D
var ring_bands := {}
var bolt_pool: Array = []
var round_pool: Array[MeshInstance3D] = []
var round_mesh: ArrayMesh
var blast_pool: Array = []
var spark_pool: Array = []
var bolt_shader: Shader
var wear_shader: Shader
var fire_shader: Shader
var shock_shader: Shader
var smoke_shader: Shader
var streak_shader: Shader
var screen_shader := preload("res://world/screen.gdshader")
var screen_mesh := SphereMesh.new()
var nav_seats := {}
var plate_mat: StandardMaterial3D
var space := WorldEnvironment.new()
var arena_globe: MeshInstance3D
var arena_ring: MeshInstance3D
var arena_origin := Vector3.ZERO
var star_volume := preload("res://world/stellar_field.gd").new()
var chart_sky: Sky
var sky_mat := ShaderMaterial.new()
var void_sky := Sky.new()
var rocks: Array[MeshInstance3D] = []
var dust_shadows: Array[MeshInstance3D] = []
var flash_light := OmniLight3D.new()
var fighting := false


func _ready() -> void:
	var vapor := SectorArt.vapor()
	sky_mat.shader = preload("res://world/reach.gdshader")
	sky_mat.set_shader_parameter("vapor", vapor)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("90addd")
	env.ambient_light_energy = 0.32
	chart_sky = env.sky
	chart_sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	env.tonemap_white = 1.6
	# Bloom costs a phone more than it gives back at arm's length.
	env.glow_enabled = not ScreenKit.wants_touch()
	env.glow_intensity = 0.62
	env.glow_strength = 1.02
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 0.82
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var battle_sky := ShaderMaterial.new()
	battle_sky.shader = preload("res://world/umbra.gdshader")
	battle_sky.set_shader_parameter("vapor", vapor)
	battle_sky.set_shader_parameter("ember", Game.sim != null and not Game.sim.gauntlet.is_empty())
	void_sky.sky_material = battle_sky
	void_sky.radiance_size = Sky.RADIANCE_SIZE_32
	space.environment = env
	add_child(space)
	add_child(star_volume)
	_light(Vector3(-37, -38, 0), Color("ffdfbd"), 1.18, true)
	_light(Vector3(-12, 145, 0), Color("77bdff"), 0.74)
	flash_light.hide()
	flash_light.light_color = Color("ff9c3f")
	flash_light.omni_range = 155.
	add_child(flash_light)
	soot.albedo_color = Color("302c29")
	signal_lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	signal_lamp.albedo_color = Color("ff3c21")
	plume.top_radius = 0.0
	plume.bottom_radius = 1.0
	plume.radial_segments = 12
	muzzle.radius = 1.15
	muzzle.height = 2.3
	muzzle.radial_segments = 10
	muzzle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	muzzle_mat.albedo_color = Color("ffe2a4")
	muzzle_mat.emission_enabled = true
	muzzle_mat.emission = Color("ffb15a")
	muzzle_mat.emission_energy_multiplier = 2.4
	for warm in [true, false]:
		var flame := ShaderMaterial.new()
		flame.shader = preload("res://world/exhaust.gdshader")
		flame.set_shader_parameter("tint", Color("ff823c") if warm else Color("47caff"))
		flames[warm] = flame
	screen_mesh.radius = 1.0
	screen_mesh.height = 2.0
	screen_mesh.radial_segments = 40
	screen_mesh.rings = 20
	bolt_shader = preload("res://world/bolt.gdshader")
	wear_shader = preload("res://world/wear.gdshader")
	fire_shader = preload("res://world/fire.gdshader")
	shock_shader = preload("res://world/shock.gdshader")
	smoke_shader = preload("res://world/smoke.gdshader")
	streak_shader = preload("res://world/streak.gdshader")
	plate_mat = StandardMaterial3D.new()
	plate_mat.metallic = .64
	plate_mat.roughness = .52
	plate_mat.albedo_color = Color("697075")


func _light(angles: Vector3, color: Color, power: float, shadows := false) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = angles
	lamp.light_color = color
	lamp.light_energy = power
	lamp.shadow_enabled = shadows
	lamp.directional_shadow_max_distance = 640
	add_child(lamp)


func model(id: String) -> Mesh:
	const Latch := preload("res://world/latch_models.gd")
	if id in Latch.IDS:
		return Latch.get_mesh(id)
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
	if Game.duel:
		# A distant world below the arena. Keep it separate from the flight
		# plane, campaign bodies and the camera's list of pickable targets.
		var gauntlet: bool = not sim.gauntlet.is_empty()
		arena_globe = SectorArt.globe(3450.)
		var sunlight := Vector3(-.95, .28, -.56)
		SectorArt.light_globe(arena_globe, "cinder" if gauntlet else "vellum", sunlight)
		arena_ring = SectorArt.orbit_band(Vector3(.065, 1., -.105), sunlight, gauntlet)
		SectorArt.cast_rings(arena_globe, arena_ring)
		add_child(arena_ring)
		arena_origin = Eye.world(sim.player.pos)
		_frame_globe()
		get_viewport().size_changed.connect(_frame_globe)
		arena_globe.rotation.z = -.31
		arena_globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(arena_globe)
		# Sparse silhouettes below the flight plane; they are scenery, not ore.
		var stones := [_rock("rock_0", 48), _rock("rock_2", 44), _rock("rock_4", 36)]
		var rng := RandomNumberGenerator.new()
		rng.seed = 821
		var dust := PlaneMesh.new()
		var shade := ShaderMaterial.new()
		shade.shader = preload("res://world/dust_shadow.gdshader")
		dust.material = shade
		for i in 18:
			var rock := _instance(self, stones[i % 3], Vector3.ZERO, rng.randf_range(3, 22))
			rock.position = Eye.world(sim.player.pos + Vector2(rng.randf_range(-550, 550), rng.randf_range(-580, 240)), -rng.randf_range(54, 195))
			# Cut a clear firing lane between two outcrops below the duel.
			if i < 3:
				var shelf := [Vector3(-62,-65,-242), Vector3(-109,-72,-204), Vector3(231,-85,-42)]
				rock.position = Eye.world(sim.player.pos) + shelf[i]
				rock.scale = Vector3.ONE * (32.0 if i == 0 else 21.0)
			rock.scale.x *= rng.randf_range(1.1, 1.45)
			rock.rotation = Vector3(i, i * 3.5, i * 1.7)
			rocks.append(rock)
			var shadow := _instance(self, dust)
			shadow.scale = Vector3(1.5, 1., 5.25) * rock.scale.y
			shadow.rotation.y = -.78
			shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dust_shadows.append(shadow)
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
			var sunward := Eye.world(-body.pos.normalized(), .52)
			var band := SectorArt.orbit_band(Vector3(-.19, 1., .27), sunward, false)
			band.scale = Vector3.ONE * body.radius
			band.position = globe.position
			add_child(band)
			SectorArt.cast_rings(globe, band)
			ring_bands[body.id] = band
		if body.junk:
			for i in 6:
				var chunk := _instance(self, model(BodyRender.DEBRIS[i % 3]), globe.position, 0.72)
				finish.plate(chunk, finish.AMBER, 2.0)
				debris.append({"obj": chunk, "body": body, "index": i})
	sun = SectorArt.star(sim.defs.system.star.radius)
	add_child(sun)
	station = _instance(self, model("latch"), Eye.world(sim.pocket_pos, LATCH_Y), LATCH_SCALE)
	finish.plate(station, finish.ICE, 2.6)
	_dress_hub()
	_raise_city(sim)
	for id in DOCK_ANGLES:
		var center := Vector2.from_angle(-deg_to_rad(DOCK_ANGLES[id])) * 22.5
		docks[id] = _instance(station, model(id), Eye.world(center), 1.13)
		finish.plate(docks[id], finish.AMBER, 2.0)
	docks.kale = _instance(docks.dome, model("ember_kale"), Vector3(-1.8, 4.2, 0.8), 0.42)
	docks.hen = _instance(docks.dome, model("ash_hen"), Vector3(1.8, 4.2, 1), 0.52)
	docks.lichen = _instance(docks.dome, model("lamp_lichen"), Vector3(-1.1, 4.2, -1.5))
	docks.moth = _instance(docks.dome, model("lamp_moth"), Vector3(0.2, 5.6, -0.4), 0.22)
	docks.kiln = _instance(docks.dome, model("glasswheat"), Vector3(0.2, 4.2, -1.6))
	docks.newt = _instance(docks.dome, model("cinder_newt"), Vector3(1.4, 5.5, -0.2), 0.2)
	docks.reed = _instance(docks.dome, model("rime_reed"), Vector3(-1.6, 4.2, 1.5))
	docks.hare = _instance(docks.dome, model("rime_hare"), Vector3(-0.4, 5.4, 1.3), 0.2)
	for key in ["kale","hen","lichen","moth","kiln","newt","reed","hare"]:
		finish.specimen(docks[key],key in ["kale","lichen","kiln","reed"])
	var ward_mesh := SphereMesh.new()
	docks.ward = _instance(docks.dome, ward_mesh, Vector3(0, 6.4, 0), 0.28)
	ward_mesh.material = _emissive(Color("d7b4ff"))
	finish.corona(docks.ward, Vector3.ZERO, 10, Color("c796ff"))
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
	if Game.duel:
		_arena_belt(sim.player.pos)
		_shingle()


# Keep the lit limb high and clear of the opening lock on narrow displays.
func _frame_globe() -> void:
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var wide := smoothstep(.65, 1.68, aspect)
	var offset := Vector3(1680, -4620, -11400).lerp(Vector3(8040, -4010, -11500), wide)
	arena_globe.position = arena_origin + offset
	arena_globe.scale = Vector3.ONE * lerpf(.65, 1., wide)
	arena_ring.position = arena_globe.position
	arena_ring.scale = arena_globe.scale * arena_globe.mesh.radius


# The campaign ore batch is idle in practice. Reuse it for two distant
# streams of shards below the arena, without adding simulation objects.
func _arena_belt(origin: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7703
	distant.instance_count = 144
	for i in distant.instance_count:
		var side := -1.0 if i % 2 == 0 else 1.0
		var along := rng.randf_range(-610., 610.)
		var offset := Vector2(side * 360. + along * .58 + rng.randfn(0., 48.), along - 430.)
		var pos := Eye.world(origin + offset, -rng.randf_range(205., 340.))
		var radius := 1.2 + pow(rng.randf(), 3.) * 8.
		var basis := Basis(Vector3.UP, rng.randf_range(0., TAU)).scaled(Vector3(1.55, .8, 1.) * radius)
		distant.set_instance_transform(i, Transform3D(basis, pos))
		distant.set_instance_color(i, Color("7386aa").lerp(Color("b29e9b"), rng.randf()))


# Fine debris scattered in fans off the shelf. One static batch per arena.
func _shingle() -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = distant.mesh
	batch.instance_count = 384
	var rng := RandomNumberGenerator.new()
	rng.seed = 4138
	for i in batch.instance_count:
		var rock := rocks[i % rocks.size()]
		var offset := Vector3(rng.randfn(), rng.randfn() * .36, rng.randfn())
		offset *= rock.scale.y * 2.4
		offset.x += offset.z * .83
		var spin := Basis(Vector3.UP, rng.randf() * TAU)
		var radius := .31 + 1.86 * pow(rng.randf(), 4.)
		var point := rock.position + offset
		point.y = minf(-32., point.y)
		batch.set_instance_transform(i, Transform3D(spin.scaled(Vector3(1.45, .8, 1.) * radius), point))
		batch.set_instance_color(i, Color("638491").lightened(rng.randf() * .4))
	var chips := MultiMeshInstance3D.new()
	chips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chips.multimesh = batch
	add_child(chips)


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
	finish.plate(_instance(city, deck_mesh, Vector3(0, 24, 0)), finish.ICE, 0.15)
	var ring := TorusMesh.new()
	ring.inner_radius = 550.0
	ring.outer_radius = 626.0
	ring.rings = 112
	ring.material = dark
	city_spin = Node3D.new()
	city_spin.position = Vector3(0, 20, 0)
	city.add_child(city_spin)
	var halo := _instance(city_spin, ring)
	halo.rotation.x = -0.04
	finish.plate(halo, finish.ICE, 0.15)
	var inner := TorusMesh.new()
	inner.inner_radius = 280.0
	inner.outer_radius = 310.0
	inner.material = dark
	city_inner = Node3D.new()
	city.add_child(city_inner)
	var inner_band := _instance(city_inner, inner, Vector3(0, 58, 0))
	inner_band.rotation.x = 0.16
	finish.plate(inner_band, finish.AMBER, 0.2)
	var spire_mesh := CylinderMesh.new()
	spire_mesh.top_radius = 16.0
	spire_mesh.bottom_radius = 54.0
	spire_mesh.height = 420.0
	spire_mesh.material = steel
	finish.plate(_instance(city, spire_mesh, Vector3(0, 250, 0)), finish.AMBER, 0.45)
	var lamp := SphereMesh.new()
	lamp.radius = 22.0
	lamp.height = 44.0
	lamp.material = warm
	_instance(city, lamp, Vector3(0, 470, 0))
	finish.corona(city, Vector3(0, 470, 0), 360, finish.AMBER)
	_districts(steel, dark)
	for i in 14:
		var tower := BoxMesh.new()
		var tall := 110.0 + float(i % 5) * 38.0
		tower.size = Vector3(42, tall, 42)
		tower.material = steel if i % 2 == 0 else dark
		var ang := TAU * float(i) / 14.0
		var block := _instance(city, tower, Vector3(cos(ang) * 500.0, 40.0 + tall * 0.5, sin(ang) * 500.0))
		block.rotation.y = -ang
		finish.plate(block, finish.AMBER if i % 3 == 0 else finish.ICE, .48)
		var window := BoxMesh.new()
		window.size = Vector3(8, 18, 8)
		window.material = warm
		var window_lamp := _instance(block, window, Vector3(0, tall * 0.5, 0))
		city_windows.append({"node": window_lamp, "phase": float(i) * 0.7, "rate": 1.4 + float(i % 4) * 0.35})
	city_tram = _instance(city, model("salvage_tender"), Vector3(520, 78, 0), 3.0)
	finish.plate(city_tram, finish.AMBER)


func _districts(steel: Material, dark: Material) -> void:
	# Anchor a terraced skyline between the radial berths. Batch hundreds of
	# individual buildings into one draw instead of one node per building.
	var buildings := MultiMesh.new()
	buildings.transform_format = MultiMesh.TRANSFORM_3D
	buildings.mesh = BoxMesh.new()
	var lots: Array[Transform3D] = []
	for belt in 5:
		var radius := [126., 184., 245., 373., 433.][belt] as float
		var count := (belt + 2) * 14
		for i in count:
			if i % (belt + 2) == 0:
				continue
			var angle := TAU * i / count
			var height := 35.0 + (i * 79 + belt * 13) % 104
			if belt == 0:
				height += 86.0
			var axis := Basis(Vector3.UP, -angle)
			var origin := axis * Vector3(radius, 42 + height * .5, 0)
			lots.append(Transform3D(axis.scaled_local(Vector3(40, height, 24)), origin))
			if i % 3 == 0:
				lots.append(Transform3D(axis.scaled_local(Vector3(22, 25, 14)), origin + Vector3.UP * (height * .5 + 12)))
	buildings.instance_count = lots.size()
	for i in lots.size():
		buildings.set_instance_transform(i, lots[i])
	var skyline := MultiMeshInstance3D.new()
	skyline.multimesh = buildings
	var windows := ShaderMaterial.new()
	windows.shader = preload("res://world/district.gdshader")
	skyline.material_override = windows
	city.add_child(skyline)
	for profile in [[610, -22, 52], [524, -72, 48], [390, -141, 90], [156, 112, 50], [81, 277, 52], [65, 372, 30]]:
		var drum := CylinderMesh.new()
		drum.radial_segments = 96
		drum.top_radius = profile[0]
		drum.bottom_radius = profile[0] * .88
		drum.height = profile[2]
		drum.material = steel if profile[1] > 0 else dark
		finish.plate(_instance(city, drum, Vector3.UP * profile[1]), finish.ICE, .35)
		var strip := TorusMesh.new()
		strip.inner_radius = profile[0] - 5
		strip.outer_radius = profile[0] + 2
		strip.rings = 112
		strip.ring_segments = 6
		strip.material = _emissive(finish.AMBER if profile[1] < 0 else finish.ICE)
		_instance(city, strip, Vector3.UP * (profile[1] + profile[2] * .42))
	var pier := BoxMesh.new()
	pier.size = Vector3(202, 31, 58)
	pier.material = steel
	for i in 14:
		var angle := TAU * i / 14
		var dock := _instance(city, pier, Vector3(cos(angle) * 628, 64, sin(angle) * 628))
		dock.rotation.y = -angle
		finish.plate(dock, finish.AMBER, .4)
		finish.corona(dock, Vector3(102, 17, 0), 114, finish.ICE)


func _planet(id: String, radius: float, pos: Vector2, style: String = "") -> MeshInstance3D:
	var globe := SectorArt.globe(radius)
	var look := style if style != "" else id
	if look not in ["cinder", "mire", "vellum", "moon"]:
		look = "cinder"
	SectorArt.light_globe(globe, look, Eye.world(-pos.normalized(), 0.52))
	globe.position = Eye.world(pos)
	add_child(globe)
	return globe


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
	var rime: Dictionary = claim.get("rime", {})
	docks.reed.visible = rime.get("id", "") != ""
	docks.reed.scale = Vector3.ONE * (0.44 if rime.get("ready", false) else 0.22)
	var hare: Dictionary = claim.get("hare", {})
	docks.hare.visible = hare.get("id", "") != ""
	docks.ward.visible = bool(claim.get("defense", {}).get("ward", false))
	for key in docks:
		var cold: bool = claim.get("frozen", false) or (key == "hen" and not animal.get("alive", false)) or (key == "moth" and not moth.get("alive", false)) or (key == "newt" and not newt.get("alive", false)) or (key == "hare" and not hare.get("alive", false))
		docks[key].material_override = soot if cold else null
	signal_lamp.albedo_color = Color("ff3c21") if sin(sim.time * 4) > 0.4 else Color("672018")


func _ship(key: String, hull: String, unit: Dictionary, shapes: Array, wreck := false) -> void:
	var equipment := Fit.live_modules(unit) if not wreck and hull in finish.equipment.SOCKETS else []
	if not fleet.has(key) or fleet[key].equipment != equipment or fleet[key].hull != hull or fleet[key].shapes != shapes or fleet[key].paint != unit.get("paint", ""):
		if fleet.has(key):
			fleet[key].obj.hide()
			fleet[key].obj.queue_free()
		var ship := _instance(self, model(hull))
		var trim := Color("ff6650") if unit.get("team") == "red_keel" else finish.ICE
		var battery: DeckGun
		if not wreck:
			if unit.has("paint"):
				trim = SectorSim.Penetration.LIVERY[unit.paint]
			var wing: String = unit.get("blueprint","")
			trim = finish.WINGS.get(wing,trim)
			finish.plate(ship, trim, 1.0 if Silhouette.SPINES.has(hull) else 1.75,
				unit.has("paint") or finish.WINGS.has(wing),unit.get("plating","Stock"))
			if DeckGun.MOUNTS.has(hull) and (is_same(unit,Game.sim.player) or unit.get("ai",{}).get("duel",false)):
				battery = DeckGun.new()
		for shape in shapes:
			var part := _instance(ship, model(Silhouette.fitting_id(hull, shape)))
			finish.plate(part, finish.AMBER if shape in ["coil", "lance", "sponson"] else trim, 1.6)
			part.transform = Silhouette.mount(hull, shape)
			part.set_meta("shape", shape)
			part.set_meta("rest", part.transform)
		# Keep installed fittings first in mount order for the outfitting inspector.
		if battery != null:
			ship.add_child(battery)
			battery.build(hull, trim)
		if not wreck:
			finish.engine_detail(ship,hull,shapes)
			finish.equipment.mount(ship,hull,equipment)
		var jets := Node3D.new()
		ship.add_child(jets)
		var glows: Array = []
		for jet in Silhouette.exhaust_seats(hull, shapes):
			# Pulse around the nozzle, not the ship pivot.
			var seat := Node3D.new()
			seat.position = Vector3(jet[0], 0, jet[1])
			seat.set_meta("bell_radius", float(jet[2]))
			jets.add_child(seat)
			var tail := _instance(seat, plume, Vector3(-jet[2] * 3.0, 0, 0))
			tail.rotation.z = PI / 2
			tail.scale = Vector3(1, 3, 1) * float(jet[2])
			tail.material_override = flames[Silhouette.warm_jet(hull, jet)]
			tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tail.set_meta("rest", tail.scale)
			var glow := _instance(seat, muzzle, Vector3.ZERO, 0.35)
			glow.material_override = _bolt_mat(Color("ffb15a") if Silhouette.warm_jet(hull, jet) else Color("7ee7ff"))
			finish.corona(seat, Vector3.LEFT * 0.5, 9.0 * jet[2], finish.AMBER if Silhouette.warm_jet(hull, jet) else finish.ICE)
			glows.append(glow)
		var flash := _instance(ship, muzzle, Vector3(ship.mesh.get_aabb().end.x + 0.6, 0.4, 0), 0.85)
		var flash_mat := muzzle_mat.duplicate()
		flash.material_override = flash_mat
		flash.visible = false
		var wear := ShaderMaterial.new()
		wear.shader = wear_shader
		var lights := _nav_lights(ship, hull)
		var sparks := _spark_points(ship)
		var halo := _boss_halo(ship)
		fleet[key] = {
			"equipment": equipment, "paint": unit.get("paint", ""), "battery": battery, "obj": ship, "hull": hull, "shapes": shapes, "jets": jets, "flash": flash,
			"wear": wear, "lights": lights, "sparks": sparks, "halo": halo, "glows": glows,
			"flash_mat": flash_mat, "screen": null, "breaches": [],
		}
	var entry: Dictionary = fleet[key]
	var obj: MeshInstance3D = entry.obj
	obj.visible = true
	var facing := float(unit.get("rot", deg_to_rad(key.hash() % 360)))
	var bearing := float(unit.get("fire_angle", facing))
	var kick := float(unit.get("recoil", 0.0)) * 1.1
	obj.position = Eye.world(unit.pos - Vector2.from_angle(bearing) * kick)
	obj.rotation.y = -facing
	var spool := float(unit.get("spool", 1.0 if unit.get("thrusting", false) else 0.0))
	entry.jets.visible = not wreck and spool > 0.05
	if entry.jets.visible:
		for seat in entry.jets.get_children():
			seat.scale.x = 1.0 + 0.045 * sin(Game.sim.time * 32)
			var tail := seat.get_child(0) as MeshInstance3D
			if tail != null and tail.has_meta("rest"):
				# Scale around the bell. Shrinking about the mesh centre leaves
				# a gap between the engine and its exhaust at partial throttle.
				var throttle := clampf(spool, 0., 1.)
				var width := lerpf(.48, 1., throttle)
				tail.scale = tail.get_meta("rest") * Vector3(width, .16 + 1.32 * throttle, width)
				tail.position.x = -tail.scale.y
	var flash: MeshInstance3D = entry.flash
	var flare := float(unit.get("flash", 0.0))
	var phase := float(absi(str(unit.get("agent_id", key)).hash()) % 628) * 0.01
	var clock := float(Game.sim.time)
	if entry.battery != null:
		var captain: bool = is_same(unit,Game.sim.player)
		var aiming := battery_aim if captain and is_finite(battery_aim) else facing
		entry.battery.sync(unit,clock,battery_active if captain else true,aiming,battery_charge if captain else 0.)
	flash.visible = flare > 0.05 and not wreck
	if flash.visible:
		var aim := Vector2.from_angle(bearing - facing) * float(unit.get("muzzle", 28.0))
		flash.position = Eye.world(aim, 4.8)
	flash.scale = Vector3.ONE * (0.45 + flare * 1.35)
	var boss := SectorSim.is_boss(unit)
	var wear_amt := 1.0 if wreck else 0.0
	if unit.has("hp") and unit.has("max_hp") and not wreck:
		wear_amt = clampf(1.0 - float(unit.hp) / maxf(1.0, float(unit.max_hp)), 0.0, 1.0)
	if wreck:
		# A wreck inherits its ship's attitude at the instant of destruction.
		var age := maxf(0.0, clock - float(unit.get("broken_at", 0.0)))
		var settle := 1.0 - exp(-age * 0.85)
		obj.rotation = Vector3(0.42 * settle, -facing + age * 0.095, 0.19 * settle)
		obj.scale = Vector3.ONE * (1.08 if boss else 1.0) * (1.0 - .16 * settle)
		obj.material_override = soot
	else:
		var breath := 0.85 if boss else 0.42
		obj.position.y += sin(clock * (0.85 if boss else 1.25) + phase) * breath
		# +X is the longitudinal axis. Apply roll locally after heading.
		obj.basis = Basis(Vector3.UP, -facing) * Basis(Vector3.RIGHT, -float(unit.get("bank", 0.0)))
		obj.rotate_object_local(Vector3.BACK, spool * .027 + sin(clock * .7 + phase) * .012)
		obj.scale = Vector3.ONE * (1.08 if boss else 1.0)
		obj.material_override = null
	_paint_life(entry, unit, wear_amt, wreck, boss, clock, phase, flare)
	if not wreck:
		_paint_screen(entry, unit, facing, clock)
	var burn := smoothstep(.47, .84, wear_amt)
	if wreck:
		burn = 1.0 - smoothstep(1.0, 4.2, clock - float(unit.get("broken_at", -5.0)))
	_breaches(entry, burn, clock, phase)
	var size := obj.mesh.get_aabb().size * obj.scale
	_target(unit.pos, obj.position, maxf(size.x, size.z) * 0.44, maxf(4, size.y * 0.55))


## The shell is built the first time a hull needs one, then only shown on a hit,
## while it breaks, or while the captain holds the Aegis up.
func _paint_screen(entry: Dictionary, unit: Dictionary, facing: float, clock: float) -> void:
	var hit := float(unit.get("screen_hit", 0.0))
	var broken := float(unit.get("screen_down", 0.0))
	var steady := 0.0
	var pulse := 0.0
	var perfect := false
	var angle := float(unit.get("screen_dir", facing)) - facing
	if is_same(unit, Game.sim.player):
		var salvo: Salvo = Game.sim.salvo
		steady = smoothstep(0.0, 0.25, salvo.shield)
		pulse = salvo.block_flash
		perfect = salvo.perfect_block
		if pulse > hit:
			hit = pulse
			angle = salvo.block_angle - facing
	var seen := hit > 0.01 or broken > 0.01 or steady > 0.01
	if entry.screen == null:
		if not seen:
			return
		var box: AABB = entry.obj.mesh.get_aabb()
		var shell := _instance(entry.obj, screen_mesh, box.get_center())
		shell.scale = box.size * 0.5 * Vector3(1.24, 1.5, 1.34) + Vector3.ONE * 2.5
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = screen_shader
		mat.set_shader_parameter("extent", Vector2(shell.scale.x, shell.scale.z))
		mat.set_shader_parameter("cells", clampf(box.size.x * 0.16, 5.0, 13.0))
		mat.set_shader_parameter("tint", Color("ff8a6a") if str(unit.get("team", "")) == "red_keel" else Color("62b4ff"))
		shell.material_override = mat
		entry.screen = shell
	var node: MeshInstance3D = entry.screen
	node.visible = seen
	if not seen:
		return
	var paint: ShaderMaterial = node.material_override
	paint.set_shader_parameter("toward", Vector3(cos(angle), 0.25, sin(angle)) / node.scale)
	paint.set_shader_parameter("parry", pulse if perfect else 0.0)
	paint.set_shader_parameter("hit", hit)
	paint.set_shader_parameter("broken", broken)
	paint.set_shader_parameter("steady", steady)
	paint.set_shader_parameter("clock", clock)


func _clear_lost(sim) -> void:
	if fleet.size() < 24:
		return
	var known := {}
	for unit in sim.actors + sim.wrecks + [sim.player]:
		known[unit.id] = true
	for item in sim.craft:
		known[item.uid] = true
	for key in fleet.keys():
		if not known.has(key):
			fleet[key].obj.queue_free()
			fleet.erase(key)


func sync(sim, cam: Eye) -> void:
	star_volume.sync(cam,sky_mat,Game.combat)
	if fighting != Game.combat:
		fighting = Game.combat
		space.environment.sky = void_sky if fighting else chart_sky
		space.environment.ambient_light_energy = 0.18 if fighting else 0.26
		var lamps := [.88, .69] if fighting else [1.02, .66]
		for child in get_children():
			if child is DirectionalLight3D:
				var key := lamps.size() == 2
				child.light_energy = lamps.pop_front()
				if key:
					child.light_color = Color("ffdfba") if fighting else Color("ffdfbd")
					child.rotation_degrees = Vector3(-24,-46,0) if fighting else Vector3(-37,-38,0)
				else:
					child.light_color = Color("66bcff") if fighting else Color("77bdff")
	var weather := sin(sim.time * .012) * .14
	if arena_globe != null:
		arena_globe.material_override.set_shader_parameter("weather", weather)
		arena_globe.rotation.y = sim.time * .0035
	for i in rocks.size():
		var rock := rocks[i]
		rock.rotation.y = i * 3.5 + sim.time * 0.08
		rock.position.x = wrapf(rock.position.x - sim.player.pos.x, -550, 550) + sim.player.pos.x
		rock.position.z = wrapf(rock.position.z - sim.player.pos.y, -580, 240) + sim.player.pos.y
		var shadow := dust_shadows[i]
		shadow.position = rock.position + Vector3(-3.38, -.52, 3.38) * rock.scale.y
	targets.clear()
	# On the compass, keep the path to the inspected point clear instead
	# of cutting away a globe because the ship happens to sit behind it.
	var pivot := cam.observer if cam.mode == "compass" else Eye.world(sim.player.pos)
	for body in sim.planets:
		var globe: MeshInstance3D = planets[body.id]
		globe.material_override.set_shader_parameter("weather", weather)
		globe.rotation.y = sim.time * body.spin * 0.16
		# The simulated flight plane passes through each planet. Never bury
		# the keel (or the eye) inside an opaque globe during a flyby.
		var nearest := Geometry3D.get_closest_point_to_segment(globe.position, cam.global_position, pivot)
		globe.visible = nearest.distance_to(globe.position) > body.radius or (cam.mode == "compass" and pivot.distance_to(globe.position) < body.radius)
		if ring_bands.has(body.id):
			ring_bands[body.id].visible = globe.visible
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
	_sync_station(sim)
	_target(sim.pocket_pos, station.position, SectorSim.LATCH_RADIUS, 22)
	if city != null:
		_target(sim.city_pos, city.position, float(sim.defs.system.city.radius), 220.0)
	_target(sim.pocket_pos, station.position + Vector3.UP * 36, 22, 45)
	var sun_r: float = sim.defs.system.star.radius
	var closest := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, cam.global_position, pivot)
	sun.visible = closest.length() > sun_r or (cam.mode == "compass" and pivot.length() < sun_r)
	if sun.visible:
		sun.rotation.y = sim.time * .012
		sun.material_override.set_shader_parameter("phase", sim.time * .26)
		sun.get_node("Atmosphere").material_override.set_shader_parameter("phase", sim.time * .26)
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
	_clear_lost(sim)
	_sync_fire(sim, cam)
	# Only the campaign has recoverable salvage around a wreck.
	if not Game.duel:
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
	var chart := Game.zoom < 0.28 or cam.mode in ["tactical", "compass"]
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
		if cam.mode != "compass" and distance < size * 55 and Geometry3D.get_closest_point_to_segment(pos, eye, keel).distance_to(pos) < size * 0.92:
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
			if deposit is MultiMeshInstance3D:
				deposit.visible = distance < size * 18.
				continue
			var cluster: Dictionary = deposit.get_meta("cluster")
			var units: float = node.loads.get(cluster.mat, 0) - cluster.threshold
			deposit.visible = units > 0
			if deposit.visible:
				deposit.scale = Vector3.ONE * cluster.width * 0.092 * sqrt(minf(1, units / cluster.units))
		if sim.gather.get("active", false) and node.id == sim.gather.target:
			obj.position.y += sin(sim.time * 48) * (0.7 + sim.gather.progress * 2.4)
			if rock and PlasmaHarvest.remaining(node) > 0:
				var id: String = node.visual.image
				if not cutters.has(id):
					cutters[id] = obj.mesh.surface_get_material(0).duplicate()
				var stone: ShaderMaterial = cutters[id]
				var nose := Eye.world(BodyRender.aim_pose(sim).muzzle, 6.)
				stone.set_shader_parameter("contact", obj.to_local(nose).normalized())
				stone.set_shader_parameter("cut", float(sim.gather.progress) + .01)
				obj.material_override = stone
	distant.visible_instance_count = count
	for key in fields.keys():
		if not close.has(key):
			fields[key].queue_free()
			fields.erase(key)


func _body(node: Dictionary) -> MeshInstance3D:
	var size := float(node.size)
	if node.kind == "derelict":
		var hulk := _instance(self, model(node.class_id), Vector3.ZERO, size / 34.0)
		finish.plate(hulk, finish.AMBER)
		hulk.rotation.z = 0.52
		return hulk
	var id: String = node.visual.image
	if node.kind == "wreckage":
		var piece := model(id)
		var wreckage := _instance(self, piece, Vector3.ZERO, size * 2 / piece.get_aabb().size.x)
		finish.plate(wreckage, finish.AMBER, 2.0)
		return wreckage
	if not meshes.has(id):
		meshes[id] = _rock(id, 44)
	var obj := _instance(self, meshes[id], Vector3.ZERO, size)
	if size >= 34.:
		obj.add_child(SectorArt.ejecta(distant.mesh, node.seed))
	var relief := _relief(id)
	for cluster in node.visual.ore:
		var offset: Vector2 = cluster.pos / size
		var height := sqrt(maxf(.01, 1.0 - offset.length_squared()))
		var normal := Eye.world(offset, height)
		var deposit := _instance(obj, model(cluster.mat), _stone_point(normal, relief) * .93)
		deposit.quaternion = Quaternion(Vector3.UP, normal) * Quaternion(Vector3.UP, cluster.rot)
		_mineral(deposit, cluster.mat)
		deposit.set_meta("cluster", cluster.merged({"width": cluster.width / size}, true))
	return obj


func _mineral(deposit: MeshInstance3D, id: String) -> void:
	if not Game.defs.harvest.materials.has(id):
		# Salvage embedded in a meteor (e.g. shard) uses the wreck finish.
		finish.plate(deposit, finish.AMBER, 2.0)
		return
	var spec: Dictionary = Game.defs.harvest.materials[id]
	for i in deposit.mesh.get_surface_count():
		var key := [id, i]
		if not minerals.has(key):
			var coat := deposit.mesh.surface_get_material(i) as StandardMaterial3D
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://world/mineral.gdshader")
			mat.set_shader_parameter("grain", SectorArt.vapor())
			mat.set_shader_parameter("base", coat.albedo_color if coat else Color(spec.albedo))
			mat.set_shader_parameter("vein", SectorArt.ore_light(id, Color(spec.vein)))
			mat.set_shader_parameter("gloss", float(spec.gloss))
			minerals[key] = mat
		deposit.set_surface_override_material(i, minerals[key])


func _rock(id: String, segments := 32) -> Mesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1
	sphere.height = 2
	sphere.radial_segments = segments
	sphere.rings = segments * 2 / 3
	var arrays := sphere.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var noise := _relief(id)
	for i in points.size():
		var n := points[i].normalized()
		points[i] = _stone_point(n, noise)
		# Sample the same relief across the UV seam and at both poles. The
		# original sphere normals made every chipped face look inflated.
		var u := n.cross(Vector3.UP if absf(n.y) < .95 else Vector3.RIGHT).normalized() * .055
		var v := n.cross(u)
		var dx := _stone_point(n + u, noise) - _stone_point(n - u, noise)
		var dy := _stone_point(n + v, noise) - _stone_point(n - v, noise)
		normals[i] = dx.cross(dy).normalized()
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://world/rock.gdshader")
	stone.set_shader_parameter("grain", SectorArt.vapor())
	stone.set_shader_parameter("relief", SectorArt.texture(id))
	stone.set_shader_parameter("distant", segments < 32)
	result.surface_set_material(0, stone)
	return result


func _relief(id: String) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = id.hash()
	noise.frequency = 1.85
	return noise


func _stone_point(direction: Vector3, noise: FastNoiseLite) -> Vector3:
	var n := direction.normalized()
	var ridge := absf(noise.get_noise_3dv(n * 2.2))
	var seam := 1. - smoothstep(.01, .14, ridge)
	var radius := .95 + .32 * noise.get_noise_3dv(n * .67) - .081 * seam
	# A bowl with a raised lip, evaluated here so the ore, lighting normals
	# and the silhouette all follow the same impact damage.
	var angle := float(noise.seed % 180) * .035
	var impact := Vector3(.8 * cos(angle), .6, .8 * sin(angle))
	var d := n.distance_to(impact) + ridge * .042
	var rim := 1. - smoothstep(.0, .13, absf(d - .43))
	radius += .073 * rim - .23 * (1. - smoothstep(.06, .41, d))
	radius = minf(radius, .76 / maxf(.1, n.dot(Vector3(-.3,-.73,.61))))
	# Sheared plates interrupt the rounded outline.
	radius = minf(radius, .79 / maxf(.1, absf(n.dot(Vector3(.82,.48,.31)))))
	return n * (radius - .09 * ridge) * Vector3(1.1, .96, .97)


func _dress_hub() -> void:
	var colors: Array[Color] = [Color("7ee7ff"), Color("ffd27a"), Color("ff6a4a")]
	var radii := [15.5, 22.4, 29.2]
	var speeds := [0.18, -0.11, 0.06]
	var tilts := [-0.08, 0.035, 0.11]
	for i in 3:
		var spin := Node3D.new()
		station.add_child(spin)
		spin.set_meta("speed", speeds[i])
		var mesh := TorusMesh.new()
		mesh.inner_radius = radii[i] - 0.32
		mesh.outer_radius = radii[i] + 0.32
		mesh.ring_segments = 8
		mesh.rings = 96
		var glow := _emissive(colors[i])
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.albedo_color.a = 0.32
		mesh.material = glow
		var band := _instance(spin, mesh)
		band.rotation.x = 0.06
		band.rotation.z = tilts[i]
		hub_rings.append(spin)
		for n in 6:
			var bulb := SphereMesh.new()
			bulb.radius = 0.42
			bulb.height = 0.84
			bulb.radial_segments = 8
			bulb.rings = 4
			bulb.material = _emissive(colors[i])
			var ang := TAU * float(n) / 6.0
			var lamp := _instance(spin, bulb, Vector3(cos(ang) * radii[i], 0.8, sin(ang) * radii[i]))
			finish.corona(lamp, Vector3.ZERO, 7.0, colors[i])
			hub_lamps.append({"node": lamp, "phase": ang + float(i), "rate": 2.1 + float(i) * 0.45 + float(n) * 0.17})
	hub_gantry = Node3D.new()
	hub_gantry.position = Vector3(22.4, 2.4, 0)
	station.add_child(hub_gantry)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("b7c0c4")
	steel.metallic = 0.62
	steel.roughness = 0.34
	var arm := BoxMesh.new()
	arm.size = Vector3(11, 0.55, 0.55)
	arm.material = steel
	_instance(hub_gantry, arm, Vector3(5.5, 0, 0))
	var claw := BoxMesh.new()
	claw.size = Vector3(0.7, 2.6, 0.7)
	claw.material = steel
	_instance(hub_gantry, claw, Vector3(11, -1.3, 0))
	hub_pod = Node3D.new()
	station.add_child(hub_pod)
	var pod := SphereMesh.new()
	pod.radius = 1.15
	pod.height = 2.3
	pod.radial_segments = 12
	pod.material = _emissive(Color("d7e6ff"))
	_instance(hub_pod, pod)


func _sync_station(sim) -> void:
	var t := float(sim.time)
	for spin in hub_rings:
		spin.rotation.y = t * float(spin.get_meta("speed"))
	for lamp in hub_lamps:
		var blink := sin(t * float(lamp.rate) + float(lamp.phase))
		var node: MeshInstance3D = lamp.node
		node.visible = blink > -0.05
		var mat := node.mesh.surface_get_material(0) as StandardMaterial3D
		if mat != null:
			mat.emission_energy_multiplier = 0.35 if blink < 0.25 else 4.2
	if hub_gantry != null:
		hub_gantry.rotation.y = sin(t * 0.33) * 0.75
		hub_gantry.position.y = 2.4 + sin(t * 0.5) * 0.35
	if hub_pod != null:
		var ang := t * 0.22
		hub_pod.position = Vector3(cos(ang) * 26.0, 3.4 + sin(t * 0.9) * 1.5, sin(ang) * 26.0)
	var frozen := bool(sim.claim.get("frozen", false))
	if not frozen and docks.has("hen") and docks.hen.visible:
		docks.hen.rotation.y = sin(t * 1.7) * 0.55
		docks.hen.position.y = 4.2 + absf(sin(t * 3.2)) * 0.2
	if not frozen and docks.has("moth") and docks.moth.visible:
		docks.moth.position.y = 5.6 + sin(t * 2.6) * 0.4
		docks.moth.rotation.y = t * 0.9
	if not frozen and docks.has("newt") and docks.newt.visible:
		docks.newt.rotation.y = sin(t * 2.1) * 0.4
	if docks.has("sentinel") and docks.sentinel.visible:
		docks.sentinel.rotation.y = sin(t * 0.45) * 0.9
	if not frozen and docks.has("kale") and docks.kale.visible:
		docks.kale.rotation.z = sin(t * 1.15) * 0.09
	if city_spin != null:
		city_spin.rotation.y = t * 0.07
	if city_inner != null:
		city_inner.rotation.y = -t * 0.12
	for window in city_windows:
		var glow: MeshInstance3D = window.node
		glow.visible = sin(t * float(window.rate) + float(window.phase)) > -0.2
	if city_tram != null:
		var tram_ang := t * 0.15
		city_tram.position = Vector3(cos(tram_ang) * 634.0, 126.0 + sin(t * 1.4) * 4.0, sin(tram_ang) * 634.0)
		city_tram.rotation.y = -tram_ang - PI * .5


## Seat a lamp on the plating: walk in from the beam until a ray from above
## lands. The bounding box alone leaves the lamps hanging off a tapered hull.
func _seat_lamp(solid: TriangleMesh, box: AABB, along: float, side: float) -> Vector3:
	var x := box.position.x + box.size.x * along
	for i in 24:
		var z := box.get_center().z + side * box.size.z * 0.5 * (0.97 - i * 0.04)
		var landed := solid.intersect_ray(Vector3(x, box.end.y + 5.0, z), Vector3.DOWN)
		if not landed.is_empty():
			return landed.position + Vector3.UP * 0.25
	return Vector3(x, box.get_center().y, box.get_center().z)


func _nav_lights(ship: MeshInstance3D, hull: String) -> Array:
	var aabb := ship.mesh.get_aabb()
	if not nav_seats.has(hull):
		var solid := ship.mesh.generate_triangle_mesh()
		nav_seats[hull] = [_seat_lamp(solid, aabb, 0.8, 0.0), _seat_lamp(solid, aabb, 0.4, -1.0), _seat_lamp(solid, aabb, 0.4, 1.0)]
	var spots: Array = nav_seats[hull]
	var seats := [
		[spots[0], Color("f7fbff")],
		[spots[1], Color("ff3b3b")],
		[spots[2], Color("3dff7a")],
	]
	var bulb_scale := clampf(aabb.size.length() * 0.008, 0.35, 1.3)
	var lights: Array = []
	for seat in seats:
		var bulb := SphereMesh.new()
		bulb.radius = 0.48
		bulb.height = 0.96
		bulb.radial_segments = 8
		bulb.rings = 4
		bulb.material = _emissive(seat[1])
		var lamp := _instance(ship, bulb, seat[0], bulb_scale)
		finish.corona(lamp, Vector3.ZERO, 5.5, seat[1])
		lights.append(lamp)
	return lights


func _spark_points(ship: MeshInstance3D) -> Array:
	var aabb := ship.mesh.get_aabb()
	var points: Array = []
	for i in 5:
		var u := float((i * 37) % 10) / 10.0
		var v := float((i * 19) % 10) / 10.0
		var at := Vector3(
			aabb.position.x + aabb.size.x * (0.15 + u * 0.7),
			aabb.position.y + aabb.size.y * (0.25 + v * 0.5),
			aabb.position.z + aabb.size.z * (0.15 + float(i % 3) * 0.28)
		)
		var bulb := SphereMesh.new()
		bulb.radius = 0.32
		bulb.height = 0.64
		bulb.radial_segments = 6
		bulb.material = _emissive(Color("ff7a32"))
		var node := _instance(ship, bulb, at)
		node.visible = false
		node.set_meta("rest", at)
		points.append(node)
	return points


func _boss_halo(ship: MeshInstance3D) -> Node3D:
	var aabb := ship.mesh.get_aabb()
	var reach := maxf(aabb.size.x, aabb.size.z) * 0.52
	var mesh := TorusMesh.new()
	mesh.inner_radius = reach
	mesh.outer_radius = reach + 0.7
	mesh.ring_segments = 48
	mesh.rings = 16
	var mat := _emissive(Color("ffb15a"))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = 0.85
	mesh.material = mat
	var spin := Node3D.new()
	spin.position = Vector3(0, aabb.size.y * 0.42, 0)
	ship.add_child(spin)
	_instance(spin, mesh)
	spin.visible = false
	return spin


func _paint_life(entry: Dictionary, unit: Dictionary, wear_amt: float, wreck: bool, boss: bool, clock: float, phase: float, flare: float) -> void:
	var wear: ShaderMaterial = entry.wear
	var hit := clampf(float(unit.get("hurt_cd", 0.0)) / 0.4, 0.0, 1.0)
	wear.set_shader_parameter("wear", wear_amt)
	wear.set_shader_parameter("hit", hit)
	var root: MeshInstance3D = entry.obj
	if hit > 0.:
		for i in range(Game.sim.impacts.size()-1,-1,-1):
			var mark: Dictionary = Game.sim.impacts[i]
			if mark.unit == unit.get("id","") and mark.has("local"):
				if mark.style == "screen":
					continue
				entry.strike_time = clock - mark.age
				entry.heat = .35 if mark.stopped else clampf(mark.frac*6.,.42,1.)
				wear.set_shader_parameter("strike",mark.local)
				wear.set_shader_parameter("radius",clampf(root.mesh.get_aabb().size.x*.23,3.,16.))
				break
	# The local scar rides the turning hull. It fades with simulation time.
	var cooling := clampf((clock-float(entry.get("strike_time",-5.)))/3.4,0.,1.)
	var heat := float(entry.get("heat",0.)) * (1.-cooling)
	wear.set_shader_parameter("heat",heat)
	var show_wear := (wear_amt > .04 or hit > .02 or heat > .01) and not wreck
	root.material_overlay = wear if show_wear else null
	for child in root.get_children():
		if child is MeshInstance3D and str(child.get_meta("shape", "")) != "":
			(child as MeshInstance3D).material_overlay = wear if show_wear else null
			if DisplayServer.get_name() != "headless":
				_flex_part(child, unit, clock, phase)
	var i := 0
	for lamp in entry.lights:
		lamp.visible = not wreck and sin(clock * (2.2 + float(i) * 0.65) + phase + float(i)) > (-0.35 if boss else -0.15)
		i += 1
	i = 0
	for spark in entry.sparks:
		var gate := 0.62 - wear_amt
		spark.visible = not wreck and wear_amt > 0.16 and sin(clock * (16.0 + float(i) * 2.5) + phase) > gate
		spark.position = spark.get_meta("rest") + Vector3(0, sin(clock * 22.0 + float(i)) * 0.18, 0)
		i += 1
	var halo: Node3D = entry.halo
	halo.visible = boss and not wreck and not fighting
	if halo.visible:
		halo.rotation = Vector3(0, clock * (0.35 if str(unit.get("team", "")) == "vellum_compact" else 0.55), 0)
	var spool := float(unit.get("spool", 0.0))
	for glow in entry.glows:
		glow.visible = not wreck
		glow.scale = Vector3.ONE * (0.18 + spool * 0.55 + sin(clock * 9.0 + phase) * 0.05)
	if flare > 0.05 and not wreck:
		var tint := _weapon_color(SectorSim.gun_style(unit))
		var flash_mat: StandardMaterial3D = entry.flash_mat
		flash_mat.albedo_color = tint
		flash_mat.emission = tint
		var flash: MeshInstance3D = entry.flash
		var style := SectorSim.gun_style(unit)
		var punch := 1.55 if style.begins_with("boss") else 1.0
		if style == "lance":
			flash.scale = Vector3(0.42, 0.42, 1.7) * (0.5 + flare * 1.6) * punch
		elif style == "coil":
			flash.scale = Vector3.ONE * (0.7 + flare * 1.8)
		else:
			flash.scale = Vector3.ONE * (0.45 + flare * 1.35) * punch


# Fire stays attached to the two damaged sections as the hull rolls.
# Allocate only when a ship actually burns, then reuse the same quads.
func _breaches(entry: Dictionary, burn: float, clock: float, phase: float) -> void:
	var cards: Array = entry.breaches
	if burn <= .01:
		for card in cards:
			card.node.hide()
		return
	var ship: MeshInstance3D = entry.obj
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var bounds := ship.mesh.get_aabb()
	if cards.is_empty():
		for spot in [Vector3(-.22, .31, .13), Vector3(.14, .28, -.14)]:
			var card := _make_card(ship, fire_shader)
			card.node.position = bounds.get_center() + bounds.size * spot
			card.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			card.mat.set_shader_parameter("tint", Color("ff6216"))
			cards.append(card)
	for i in cards.size():
		var card: Dictionary = cards[i]
		var heat := smoothstep(.42 * i, 1., burn)
		card.node.visible = heat > .015
		if not card.node.visible:
			continue
		var t := clock + phase + i * 1.7
		var flicker := .88 + .08 * sin(t * 17.) + .09 * sin(t * 31.)
		var radius := clampf(bounds.size.x * .14, 1.2, 13.) * (.41 + .59 * heat) * flicker
		card.node.global_basis = cam.global_basis.scaled(Vector3.ONE * radius)
		card.mat.set_shader_parameter("seed", t * 1.1)
		card.mat.set_shader_parameter("age", .42 + .11 * sin(t * 12.))
		card.mat.set_shader_parameter("heat", heat * 1.5)


func _flex_part(part: MeshInstance3D, unit: Dictionary, clock: float, phase: float) -> void:
	var shape := str(part.get_meta("shape"))
	var rest: Transform3D = part.get_meta("rest")
	if shape == "mast":
		part.transform = rest * Transform3D(Basis(Vector3.FORWARD, sin(clock * 1.25 + phase) * 0.07), Vector3.ZERO)
	elif shape in ["coil", "lance", "sponson"]:
		var aim := sin(clock * 0.55 + phase) * 0.12
		if str(unit.get("agent_id", "")) == str(Game.sim.player.get("agent_id", "")) and Game.sim.focus.has("pos"):
			var to: Vector2 = Game.sim.focus.pos - unit.pos
			if to.length() > 8.0:
				aim = clampf(wrapf(to.angle() - float(unit.rot), -PI, PI), -0.42, 0.42)
		var travel := 1.6 * float(unit.get("recoil", 0.0))
		part.transform = rest * Transform3D(Basis(Vector3.UP, -aim), Vector3.LEFT * travel)
	elif shape in ["blister", "plate", "composite"]:
		part.transform = rest * Transform3D(Basis(Vector3.RIGHT, sin(clock * 0.8 + phase) * 0.015), Vector3.ZERO)


# One shared opaque surface for the machined casing, nozzle, bands and fins.
# The seeker and the heavier torpedo share the +X longitudinal axis.
func _round_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := [Vector2(-7.,.91),Vector2(-5.8,.68),Vector2(-5.6,1.08),
		Vector2(-4.7,1.08),Vector2(-4.6,1.16),Vector2(-2.4,1.16),Vector2(-2.1,1.16),
		Vector2(-1.91,1.16),Vector2(-1.8,1.18),Vector2(-1.56,1.18),Vector2(-1.5,1.16),
		Vector2(2.16,1.16),Vector2(2.24,1.17),Vector2(2.44,1.17),Vector2(2.55,1.16),
		Vector2(2.8,1.16),Vector2(3.6,1.16),Vector2(4.2,1.13),Vector2(6.4,.54),Vector2(7.,.01)]
	var paint := ["495367","151c26","8595a0","232f39","596474","141c27","c58650","2f3f50","a1b2bb","233447","dce0db","284058","ce7420","314962","dce0db","f57228","283240","b2bac2","354458"]
	for i in profile.size()-1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i+1]
		surface.set_color(Color(paint[i]))
		for side in 24:
			if i==10:
				surface.set_color(Color("546571" if side%6==1 else "dce0db"))
			for corner in [0,2,1,1,2,3]:
				var p := b if corner % 2 else a
				var r := Vector2.from_angle((side + (corner >> 1))*TAU/24.)
				surface.set_normal(Vector3(a.y-b.y,r.x*(b.x-a.x),r.y*(b.x-a.x)).normalized())
				surface.add_vertex(Vector3(p.x,r.x*p.y,r.y*p.y))
	for i in 4:
		var wing := Basis(Vector3.RIGHT, i*PI*.5)
		surface.set_color(Color("a9b9c9"))
		surface.set_normal(wing*Vector3.BACK)
		for p in [Vector3(-6,1,0),Vector3(-6.6,2.65,0),Vector3(-5.1,2.65,0),
				Vector3(-6,1,0),Vector3(-5.1,2.65,0),Vector3(-2.5,1,0)]:
			surface.add_vertex(wing*p)
		# Guidance vanes and amber markings on the leading edges of the fins.
		for offset in [0.,7.4]:
			surface.set_color(Color("e07431" if offset==0. else "596b81"))
			for point in [Vector3(-6.56,2.56,0),Vector3(-6.6,2.78,0),Vector3(-4.95,2.56,0),
					Vector3(-6.56,2.56,0),Vector3(-4.95,2.56,0),Vector3(-4.85,2.34,0)]:
				var v: Vector3 = point
				if offset>0.:
					v.x += offset
					v.y = 1.05+(v.y-2.34)*1.41
				surface.add_vertex(wing*v)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.metallic = .26
	mat.roughness = .4
	surface.set_material(mat)
	return surface.commit()


func _sync_seekers(rounds: Array) -> void:
	if not rounds.is_empty() and round_mesh == null:
		round_mesh = _round_mesh()
	while round_pool.size() < rounds.size():
		var body := _instance(self,round_mesh)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		round_pool.append(body)
	for i in round_pool.size():
		var body: MeshInstance3D = round_pool[i]
		body.visible = i < rounds.size() and not rounds[i].get("dead",false)
		if not body.visible:
			continue
		var item: Dictionary = rounds[i]
		body.position = Eye.world(item.pos,5.)
		body.basis = Basis(Vector3.UP,-item.rot) * Basis(Vector3.RIGHT,item.age*5.)
		body.scale = Vector3.ONE * (1. if item.kind == "torpedo" else .67)


func _sync_fire(sim, cam: Camera3D) -> void:
	_sync_seekers(sim.salvo.seekers)
	while bolt_pool.size() < sim.projectiles.size():
		bolt_pool.append(_make_bolt())
	for i in bolt_pool.size():
		bolt_pool[i].root.visible = i < sim.projectiles.size()
	for i in sim.projectiles.size():
		_place_bolt(bolt_pool[i], sim.projectiles[i], sim.time)
	while blast_pool.size() < sim.blasts.size():
		blast_pool.append(_make_blast())
	for i in blast_pool.size():
		blast_pool[i].root.visible = i < sim.blasts.size()
	for i in sim.blasts.size():
		_place_blast(blast_pool[i], sim.blasts[i], cam)
	# One local light for the strongest visible detonation, even during a
	# six-missile spread. No per-fragment lights or additional shadow maps.
	var peak := 0.0
	for hit in sim.impacts:
		var pos := Eye.world(hit.get("contact",hit.pos),11.)
		var intensity := (1.7 + 8.*float(hit.frac)) * exp(-22.*float(hit.age))
		if intensity > peak and cam.is_position_in_frustum(pos):
			peak = intensity
			flash_light.position = pos
			flash_light.light_color = Color("7fcfff") if hit.style in ["arc","screen"] else Color("ffbe79")
	for blast in sim.blasts:
		var pos := Eye.world(blast.pos, 18. + float(blast.get("altitude", 0.)))
		if not cam.is_position_in_frustum(pos):
			continue
		var intensity := 3.1 * exp(-blast.age * 8.)
		if blast.life >= 1.:
			intensity += 5.5 * exp(-blast.age * 2.) + 3. * exp(-absf(blast.age - .56) * 12.)
		if blast.style == "arc" and blast.life < 1.:
			intensity *= .52
		if intensity > peak:
			peak = intensity
			flash_light.position = pos
			flash_light.light_color = Color("68caff") if blast.style in ["arc","aegis","discharge"] and blast.life < 1. else Color("ff993e")
	flash_light.visible = peak > .07
	flash_light.light_energy = peak
	while spark_pool.size() < sim.impacts.size():
		spark_pool.append(_make_hit())
	for i in spark_pool.size():
		spark_pool[i].root.visible = i < sim.impacts.size()
	for i in sim.impacts.size():
		_place_hit(spark_pool[i], sim.impacts[i], cam)


func _make_bolt() -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var cyl := CylinderMesh.new()
	cyl.radial_segments = 8
	var body := _instance(root, cyl)
	body.rotation.x = PI * 0.5
	var sheath_mesh := CylinderMesh.new()
	sheath_mesh.radial_segments = 8
	var sheath := _instance(root, sheath_mesh)
	sheath.rotation.x = PI * 0.5
	var head_mesh := SphereMesh.new()
	head_mesh.radial_segments = 10
	head_mesh.rings = 6
	var head := _instance(root, head_mesh)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.72
	ring_mesh.outer_radius = 1.05
	ring_mesh.ring_segments = 20
	var ring := _instance(root, ring_mesh)
	ring.rotation.x = PI * 0.5
	var ring2 := _instance(root, ring_mesh)
	ring2.rotation.x = PI * 0.5
	var twin_mesh := CylinderMesh.new()
	twin_mesh.radial_segments = 8
	var twin := _instance(root, twin_mesh)
	twin.rotation.x = PI * 0.5
	var mat := ShaderMaterial.new()
	mat.shader = bolt_shader
	var sheath_mat := ShaderMaterial.new()
	sheath_mat.shader = bolt_shader
	body.material_override = mat
	head.material_override = mat
	ring.material_override = mat
	ring2.material_override = sheath_mat
	twin.material_override = mat
	sheath.material_override = sheath_mat
	var trails: Array = []
	for i in 4:
		var streak := CylinderMesh.new()
		streak.top_radius = 0.22
		streak.bottom_radius = 0.55
		streak.height = 1.0
		streak.radial_segments = 6
		var node := _instance(root, streak)
		node.rotation.x = PI * 0.5
		var trail_mat := ShaderMaterial.new()
		trail_mat.shader = bolt_shader
		node.material_override = trail_mat
		trails.append({"node": node, "mat": trail_mat})
	root.visible = false
	return {
		"root": root, "body": body, "head": head, "ring": ring, "ring2": ring2,
		"twin": twin, "sheath": sheath, "mat": mat, "sheath_mat": sheath_mat,
		"cyl": cyl, "twin_cyl": twin_mesh, "sheath_cyl": sheath_mesh, "trails": trails,
	}


func _place_bolt(bolt: Dictionary, shot: Dictionary, time: float) -> void:
	var style := str(shot.get("style", "pulse"))
	var look := _bolt_look(style)
	var vel := Vector3(float(shot.vel.x), 0.0, float(shot.vel.y))
	if vel.length() < 1.0:
		vel = Vector3.RIGHT
	var root: Node3D = bolt.root
	root.position = Eye.world(shot.pos, 2.4)
	if style in ["raider", "boss_raider"]:
		root.position.y += sin(time * 16.0) * 0.55
	root.basis = Basis.looking_at(vel.normalized(), Vector3.UP)
	var length: float = look.length
	var radius: float = look.radius
	var cyl: CylinderMesh = bolt.cyl
	cyl.height = length
	cyl.top_radius = radius * (0.22 if style == "lance" else 0.38)
	cyl.bottom_radius = radius
	var body: MeshInstance3D = bolt.body
	var jitter := 0.0
	if style == "coil":
		jitter = sin(time * 54.0) * radius * 0.85
	body.position = Vector3((-1.5 if bool(look.twin) else 0.0) + jitter, cos(time * 47.0) * jitter, -length * 0.42)
	var sheath: CylinderMesh = bolt.sheath_cyl
	sheath.height = length * 0.72
	sheath.top_radius = radius * 1.7
	sheath.bottom_radius = radius * 2.3
	var sheath_node: MeshInstance3D = bolt.sheath
	sheath_node.position = Vector3(0, 0, -length * 0.36)
	if style == "lance":
		cyl.top_radius = radius * 0.08
		cyl.bottom_radius = radius * 0.45
	elif style in ["raider", "boss_raider"]:
		cyl.height = length * 0.48
		cyl.top_radius = radius * 0.85
		cyl.bottom_radius = radius * 1.45
	elif style == "coil":
		cyl.top_radius = radius * 0.15
		cyl.bottom_radius = radius * 0.55
	var head: MeshInstance3D = bolt.head
	head.position = Vector3(0, 0, -length * 0.9)
	var head_scale := 2.2
	if style == "lance":
		head_scale = 1.5
	elif style in ["raider", "boss_raider"]:
		head_scale = 4.4
	elif style == "coil":
		head_scale = 1.7
	head.scale = Vector3.ONE * radius * head_scale
	var ring: MeshInstance3D = bolt.ring
	ring.visible = bool(look.ring)
	ring.position = Vector3(0, 0, -length * 0.28)
	ring.scale = Vector3.ONE * (1.15 + radius)
	ring.rotation.y = time * 9.0
	var ring2: MeshInstance3D = bolt.ring2
	ring2.visible = style in ["coil", "boss_patrol"]
	ring2.position = Vector3(0, 0, -length * 0.55)
	ring2.scale = Vector3.ONE * (1.7 + radius)
	ring2.rotation.y = -time * 6.5
	var twin_cyl: CylinderMesh = bolt.twin_cyl
	twin_cyl.height = length * 0.85
	twin_cyl.top_radius = radius * 0.35
	twin_cyl.bottom_radius = radius * 0.85
	var twin: MeshInstance3D = bolt.twin
	twin.visible = bool(look.twin)
	twin.position = Vector3(1.5, 0, -length * 0.4)
	var flicker: float = look.flicker
	var mat: ShaderMaterial = bolt.mat
	mat.set_shader_parameter("tint", look.color)
	mat.set_shader_parameter("heat", 0.78 + sin(time * flicker) * 0.22)
	var sheath_mat: ShaderMaterial = bolt.sheath_mat
	var glow := 0.34 if style in ["raider", "boss_raider"] else 0.08 if style == "lance" else 0.2
	sheath_mat.set_shader_parameter("tint", look.color)
	sheath_mat.set_shader_parameter("heat", glow + sin(time * flicker * 0.5) * 0.05)
	var i := 0
	for trail in bolt.trails:
		var mote: MeshInstance3D = trail.node
		var back := length * (0.42 + float(i) * 0.3)
		mote.position = Vector3(0, 0, back)
		mote.rotation = Vector3(PI * 0.5, 0, 0)
		var thin := radius * (1.15 - float(i) * 0.22)
		mote.scale = Vector3(thin, length * 0.26, thin)
		var trail_mat: ShaderMaterial = trail.mat
		trail_mat.set_shader_parameter("tint", look.color)
		trail_mat.set_shader_parameter("heat", 0.62 - float(i) * 0.14)
		i += 1


func _bolt_look(style: String) -> Dictionary:
	match style:
		"coil":
			return {"color": Color("7ee7ff"), "length": 18.0, "radius": 0.42, "ring": true, "twin": false, "flicker": 46.0}
		"lance":
			return {"color": Color("d7c6ff"), "length": 36.0, "radius": 0.16, "ring": false, "twin": false, "flicker": 10.0}
		"sponson":
			return {"color": Color("ffb15a"), "length": 10.0, "radius": 0.48, "ring": false, "twin": true, "flicker": 22.0}
		"fighter":
			return {"color": Color("f4f7ff"), "length": 8.0, "radius": 0.24, "ring": false, "twin": false, "flicker": 30.0}
		"raider":
			return {"color": Color("ffac46"), "length": 11.0, "radius": 0.4, "ring": false, "twin": false, "flicker": 14.0}
		"boss_raider":
			return {"color": Color("ffc35c"), "length": 14.0, "radius": 0.46, "ring": false, "twin": false, "flicker": 11.0}
		"patrol":
			return {"color": Color("b7f0c8"), "length": 14.0, "radius": 0.3, "ring": false, "twin": false, "flicker": 24.0}
		"boss_patrol":
			return {"color": Color("7dffb0"), "length": 24.0, "radius": 0.52, "ring": true, "twin": false, "flicker": 16.0}
		"stake":
			return {"color": Color("ffd27a"), "length": 12.0, "radius": 0.46, "ring": false, "twin": false, "flicker": 18.0}
		"seeker", "torpedo":
			return {"color": Color("ff9a5a"), "length": 10.0, "radius": 0.4, "ring": false, "twin": false, "flicker": 28.0}
		"flak":
			return {"color": Color("ffd27a"), "length": 6.0, "radius": 0.3, "ring": false, "twin": false, "flicker": 28.0}
		"keelgun":
			return {"color": Color("ff5a2c"), "length": 30.0, "radius": 0.6, "ring": true, "twin": false, "flicker": 40.0}
		"screen", "discharge":
			return {"color": Color("6fb8ff"), "length": 8.0, "radius": 0.3, "ring": false, "twin": false, "flicker": 30.0}
		"scrape":
			return {"color": Color("c47a55"), "length": 3.5, "radius": 0.9, "ring": false, "twin": false, "flicker": 6.0}
		_:
			return {"color": Color("ffe2a4"), "length": 9.0, "radius": 0.38, "ring": false, "twin": false, "flicker": 28.0}


func _weapon_color(style: String) -> Color:
	return _bolt_look(style).color


func _make_card(parent: Node3D, shader: Shader) -> Dictionary:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var node := _instance(parent, quad)
	var mat := ShaderMaterial.new()
	mat.shader = shader
	node.material_override = mat
	return {"node": node, "mat": mat}


func _make_streak(parent: Node3D) -> Dictionary:
	var streak := CylinderMesh.new()
	streak.top_radius = 0.08
	streak.bottom_radius = 0.22
	streak.height = 1.0
	streak.radial_segments = 5
	var node := _instance(parent, streak)
	var mat := ShaderMaterial.new()
	mat.shader = streak_shader
	node.material_override = mat
	return {"node": node, "mat": mat}


func _aim_streak(node: MeshInstance3D, dir: Vector3, length: float, thick: float) -> void:
	if dir.length_squared() < 0.0004:
		dir = Vector3.UP
	dir = dir.normalized()
	node.position = dir * length * 0.45
	node.scale = Vector3.ONE
	var up := Vector3.UP
	if absf(dir.dot(up)) > 0.92:
		up = Vector3.FORWARD
	var world_dir := (node.get_parent_node_3d().global_transform.basis * dir).normalized()
	if world_dir.length_squared() < 0.0004:
		world_dir = Vector3.UP
	node.look_at(node.global_position + world_dir, up)
	node.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	node.scale = Vector3(thick, maxf(0.4, length), thick)


func _make_blast() -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var fires: Array = []
	for i in 4:
		fires.append(_make_card(root, fire_shader))
	var shocks: Array = []
	for i in 2:
		var card := _make_card(root, shock_shader)
		card.node.rotation.x = PI * 0.5
		shocks.append(card)
	var smokes: Array = []
	for i in 5:
		smokes.append(_make_card(root, smoke_shader))
	var core_mesh := SphereMesh.new()
	core_mesh.radial_segments = 12
	core_mesh.rings = 8
	var core := _instance(root, core_mesh)
	var core_mat := ShaderMaterial.new()
	core_mat.shader = bolt_shader
	core.material_override = core_mat
	var embers: Array = []
	for i in 10:
		embers.append(_make_streak(root))
	var cinders: Array = []
	for i in 8:
		var mote := SphereMesh.new()
		mote.radius = 0.22
		mote.height = 0.44
		mote.radial_segments = 6
		mote.rings = 3
		var node := _instance(root, mote)
		var mat := ShaderMaterial.new()
		mat.shader = bolt_shader
		node.material_override = mat
		cinders.append({"node": node, "mat": mat})
	var plates: Array = []
	for i in 6:
		var box := BoxMesh.new()
		box.size = Vector3(2.2 + float(i % 3) * 0.7, 0.28, 1.05 + float(i % 2) * 0.45)
		var plate := _instance(root, box)
		# Raised seams catch the flash as panels tumble away from the hull.
		var rib := BoxMesh.new()
		rib.size = Vector3(box.size.x*.94,.19,.14)
		rib.material = plate_mat
		_instance(plate,rib,Vector3(0,.16,.25))
		plate.material_override = plate_mat
		var edge := BoxMesh.new()
		edge.size = Vector3(0.18, 0.42, 0.9)
		var hot := _instance(plate, edge, Vector3(0.9, 0.12, 0))
		var mat := ShaderMaterial.new()
		mat.shader = bolt_shader
		hot.material_override = mat
		var trail := _make_streak(root)
		plates.append({"plate": plate, "hot": hot, "mat": mat, "trail": trail})
	root.visible = false
	return {
		"root": root, "fires": fires, "shocks": shocks, "smokes": smokes,
		"core": core, "core_mat": core_mat, "embers": embers, "cinders": cinders, "plates": plates,
	}


func _face(node: Node3D, cam: Camera3D) -> void:
	if cam == null:
		return
	var at := node.global_position
	var dir := at - cam.global_position
	if dir.length_squared() < 0.04:
		return
	var up := Vector3.UP
	if absf(dir.normalized().dot(up)) > 0.92:
		up = Vector3.FORWARD
	node.look_at(at + dir, up)


func _place_blast(node: Dictionary, blast: Dictionary, cam: Camera3D) -> void:
	var life := maxf(0.2, float(blast.life))
	var k := clampf(float(blast.age) / life, 0.0, 1.0)
	var power := float(blast.power)
	var boss := bool(blast.get("boss", false))
	var style := str(blast.get("style", "pulse"))
	var reach := clampf((28.0 + power * 0.62) * (0.4 + k * 1.25), 22.0, 150.0)
	var electric := life < 1. and style in ["arc", "aegis", "discharge"]
	var warhead := electric or (style in ["broadside", "starfall", "flak", "seeker", "torpedo"] and life < 1.)
	if warhead:
		reach *= 0.65
	if boss:
		reach *= 1.25
	var hull_break := life >= 1.0
	var tint := Color("ff620a") if hull_break else _weapon_color(style)
	var root: Node3D = node.root
	root.position = Eye.world(blast.pos, maxf(2., blast.get("altitude", 0.)) + k * 4.)
	var bloom := reach * (0.28 + smoothstep(0.0, 0.22, k) * 0.62)
	var heat := pow(1.0 - k, 1.05) * (1.25 if boss else 1.0)
	if hull_break:
		reach = clampf(35.0 + power * .28, 44., 83.)
		bloom = reach * (.24 + .46 * smoothstep(0., .22, k))
		heat = 1.0 - smoothstep(.29, .88, k)
		root.position.y = 6.0
		root.rotation.y = -float(blast.get("rot",0.))
	else:
		root.rotation.y = 0.
	var drift: Vector3 = Eye.world(blast.get("drift",Vector2.ZERO)) * blast.age
	var local_drift: Vector3 = root.basis.inverse() * drift
	var core: MeshInstance3D = node.core
	core.visible = k < 0.12 and style != "scrape"
	core.scale = Vector3.ONE * bloom * 0.07
	var core_mat: ShaderMaterial = node.core_mat
	core_mat.set_shader_parameter("tint", Color("fff6e8"))
	core_mat.set_shader_parameter("heat", (1.0 - k * 4.0) * (1.4 if boss else 1.0))
	var i := 0
	for fire in node.fires:
		var card: MeshInstance3D = fire.node
		var ang := float(i) * 2.4 + power
		var lobe := bloom * (0.06 + k * 0.2)
		card.position = Vector3(cos(ang) * lobe, sin(float(i)) * lobe * 0.35, sin(ang) * lobe * 0.7)
		# Sequential magazine failures launch lobes along different axes.
		var phase := k
		if hull_break:
			phase = (k - i * .066) / (1.0 - i * .066)
			var vent := Vector3(cos(ang), .23 + .11 * i, sin(ang))
			var along := [0.,-.26,.33,-.09]
			card.position = Vector3.RIGHT * float(along[i]) * reach
			card.position += vent * reach * (.065 + .40 * maxf(0.,phase))
			card.position += local_drift * maxf(0.,phase) * .52
		card.visible = phase >= 0.0 and not electric
		_face(card, cam)
		card.rotate_object_local(Vector3.BACK, float(i) * 0.85 + k)
		var layers: Array[float] = [0.46, 0.72, 0.95, 1.18]
		var wide := bloom * layers[i]
		if hull_break:
			wide = bloom * (1.05 - .067*i) * (.38 + .62 * smoothstep(0., .115, phase))
			card.scale = Vector3(wide * 1.23, wide * .94, 1.)
		elif style == "lance" and i == 0:
			card.scale = Vector3(wide * 0.32, wide * 1.45, 1.0)
		elif style == "sponson":
			card.scale = Vector3(wide * 1.35, wide * 0.7, 1.0)
		elif style == "scrape":
			card.scale = Vector3.ONE * wide * 0.35
		else:
			card.scale = Vector3.ONE * wide
		var mat: ShaderMaterial = fire.mat
		mat.set_shader_parameter("tint", tint.lerp(Color("fff1d4"), 0.55 if i == 0 else 0.12))
		mat.set_shader_parameter("heat", heat * (1.05 if i < 2 else 0.5) * (0.25 if style == "scrape" else 1.0))
		if hull_break:
			mat.set_shader_parameter("heat", heat * (.60 + .54 * exp(-absf(phase - .068) * 25.)))
		mat.set_shader_parameter("age", maxf(0., phase))
		mat.set_shader_parameter("seed", float(i) * 2.1 + power * 0.01)
		i += 1
	i = 0
	for shock in node.shocks:
		var card: MeshInstance3D = shock.node
		var wave := k if i == 0 else maxf(0.0, k - 0.12)
		var span := reach * (0.18 + (1.0 - pow(1.0 - wave, 2.2)) * 1.7)
		card.position = Vector3(0, 0.4 + float(i) * 0.6, 0)
		card.rotation.x = PI * 0.5
		card.scale = Vector3(span, span, 1.0)
		card.visible = life < 1.0 and not warhead and wave > 0.01 and wave < 0.92
		var mat: ShaderMaterial = shock.mat
		mat.set_shader_parameter("tint", tint.lerp(Color("fff4dd"), 0.35))
		mat.set_shader_parameter("heat", (1.0 - wave) * (0.7 if i == 0 else 0.35) * (0.2 if style == "scrape" else 1.0))
		if hull_break:
			wave = clampf((k - .12) / .29, 0., 1.)
			card.visible = i == 0 and wave > 0. and wave < 1.
			card.scale = Vector3.ONE * reach * (.24 + 1.25 * (1.0 - pow(1.0 - wave, 2.0)))
			mat.set_shader_parameter("heat", sin(PI * wave) * .19)
		mat.set_shader_parameter("seed", float(i) * 1.7 + power * 0.01)
		i += 1
	i = 0
	for smoke in node.smokes:
		var card: MeshInstance3D = smoke.node
		var ang := i * 2.4 + power + .3*sin(i*4.)
		var lift := k * reach * (0.28 + float(i) * 0.04)
		card.position = Vector3(cos(ang) * reach * 0.28 * k, reach * 0.08 + lift, sin(ang) * reach * 0.28 * k)
		_face(card, cam)
		card.rotate_object_local(Vector3.BACK, ang)
		if cam != null:
			var toward := cam.global_position - card.global_position
			if toward.length_squared() > 1.0:
				card.global_position += toward.normalized() * (8.0 + float(i) * 2.0)
		# Keep individual smoke puffs apart as the hull comes apart. Five
		# overlapping alpha layers would bury the fire and wreck underneath.
		card.scale = Vector3.ONE * reach * (0.15 + k * 0.18 if life >= 1.0 else 0.36 + k * 0.55)
		card.visible = k > 0.08 and not electric
		if hull_break:
			# Stretch expanding soot columns toward the ejected armour.
			var out := Vector3(cos(ang), sin(i*6.7)*.42, sin(ang))
			var stream := reach * k * (1.34 + .47 * sin(i * 8.))
			card.position = out * stream * .65 + Vector3.UP * (4.0 + k * 7.0)
			card.position += local_drift * .65
			var axis := cam.global_basis.inverse() * root.basis * out
			card.global_basis = cam.global_basis * Basis(Vector3.BACK, atan2(axis.y, axis.x))
			var width := reach * (.112 + (.25 + .11 * cos(i*4.1)) * k)
			card.scale = Vector3(stream * .79 + width*.48, width, 1.)
		var mat: ShaderMaterial = smoke.mat
		mat.set_shader_parameter("tint", tint)
		mat.set_shader_parameter("heat", 1.0 - k)
		mat.set_shader_parameter("age", k)
		mat.set_shader_parameter("seed", float(i) + 0.3)
		mat.set_shader_parameter("ejecta",hull_break)
		i += 1
	i = 0
	for ember in node.embers:
		var ang := TAU * float(i) / 10.0
		var dir := Vector3(cos(ang), sin(float(i) * 1.7) * 0.35, sin(ang))
		if style == "lance":
			dir = Vector3(0.15, (float(i) - 5.0) * 0.12, 1.0)
		elif style == "coil":
			dir = Vector3(cos(ang), 0.05, sin(ang))
		var fly := reach * (0.48 + k * 0.4) * (0.5 + float(i % 4) * 0.12)
		var mote: MeshInstance3D = ember.node
		mote.visible = i < (6 if boss else 4) and style != "scrape"
		_aim_streak(mote, dir, minf(fly * (0.18 + (1.0 - k) * 0.12), 7.0), 0.14 + power * 0.0015)
		var mat: ShaderMaterial = ember.mat
		mat.set_shader_parameter("tint", tint.lerp(Color("fff1c8"), 0.22))
		mat.set_shader_parameter("heat", (1.0 - k) * 1.15)
		i += 1
	i = 0
	for cinder in node.cinders:
		var ang := TAU * float(i) / 8.0 + 0.3
		var fly := reach * (0.22 + k * 0.62) * (0.65 + float(i % 3) * 0.12)
		var mote: MeshInstance3D = cinder.node
		mote.position = Vector3(cos(ang) * fly, sin(float(i) + k * 4.0) * reach * 0.06, sin(ang) * fly)
		mote.scale = Vector3.ONE * (0.55 + float(i % 3) * 0.25) * (1.15 - k * 0.7)
		mote.visible = style != "scrape" and not electric
		var mat: ShaderMaterial = cinder.mat
		mat.set_shader_parameter("tint", tint)
		mat.set_shader_parameter("heat", (1.0 - k) * 0.85)
		i += 1
	i = 0
	for plate in node.plates:
		var ang := i * 2.4 + power + .3*sin(i*4.)
		var ease := 1.0 - pow(1.0 - k, 3.6 if hull_break else 2.0)
		var fly := reach * (0.08 + ease * (1.26 if hull_break else .72)) * (0.7 + float(i % 4) * 0.08)
		var chunk: MeshInstance3D = plate.plate
		chunk.position = Vector3(cos(ang) * fly, sin(ang * 2.0) * reach * 0.08 * ease, sin(ang) * fly)
		chunk.rotation = Vector3(k * (2.2 + float(i) * 0.3), ang + k * 1.4, k * 0.8)
		chunk.scale = Vector3(1.5, 0.45, 0.9) * (1.8 + power * 0.015) * (1.0 - k * 0.1)
		chunk.visible = not warhead and style != "scrape"
		if hull_break:
			chunk.scale *= (1.0 - smoothstep(.7, 1., k)) * (.46 + .19 * (i % 3))
			chunk.rotation.x += k * (3. + i)
			var speed := reach * (1.34 + .47 * sin(i * 8.))
			chunk.position = Vector3(cos(ang),sin(i*6.7)*.42,sin(ang)) * speed * (.085 + k)
			chunk.position += local_drift
		var mat: ShaderMaterial = plate.mat
		mat.set_shader_parameter("tint", tint)
		mat.set_shader_parameter("heat", (1.0 - k) * 0.9)
		var trail_node: MeshInstance3D = plate.trail.node
		var away: Vector3 = chunk.position
		if away.length_squared() < 0.04:
			away = Vector3.RIGHT
		var lick := clampf(away.length() * 0.18, 1.1, 5.5)
		trail_node.visible = chunk.visible and k < .76
		_aim_streak(trail_node, -away.normalized(), lick, 0.22)
		trail_node.position += chunk.position
		var trail_mat: ShaderMaterial = plate.trail.mat
		trail_mat.set_shader_parameter("tint", tint)
		trail_mat.set_shader_parameter("heat", (1.0 - k) * 0.7)
		i += 1


func _make_hit() -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var flash := _make_card(root, fire_shader)
	var ring := _make_card(root, shock_shader)
	ring.node.rotation.x = PI * 0.5
	var puff := _make_card(root, smoke_shader)
	var sparks: Array = []
	for i in 7:
		sparks.append(_make_streak(root))
	root.visible = false
	return {"root": root, "flash": flash, "ring": ring, "puff": puff, "sparks": sparks}


func _place_hit(node: Dictionary, hit: Dictionary, cam: Camera3D) -> void:
	var frac := float(hit.get("frac", 0.2))
	var age := float(hit.age)
	var fade := clampf(1.0 - age / 1.15, 0.0, 1.0)
	var style := str(hit.get("style", "pulse"))
	var tint: Color = _weapon_color(style)
	var punch := 1.6 + frac * 18.0
	if style.begins_with("boss"):
		punch *= 1.35
	var root: Node3D = node.root
	var drift: Vector2 = hit.get("drift",Vector2.ZERO)
	root.position = Eye.world(hit.get("contact",hit.pos) + drift * age, 3.4 + age * (2.0 + frac * 6.0))
	var flash: MeshInstance3D = node.flash.node
	flash.position = Vector3.ZERO
	_face(flash, cam)
	if style == "lance":
		flash.scale = Vector3(punch * 0.28, punch * (0.7 + fade), 1.0)
	elif style == "sponson":
		flash.scale = Vector3(punch * 1.2, punch * 0.55, 1.0) * (0.45 + fade)
	elif style == "scrape":
		flash.scale = Vector3.ONE * punch * 0.35 * fade
	else:
		flash.scale = Vector3.ONE * punch * (0.4 + fade * 0.7)
	var flash_mat: ShaderMaterial = node.flash.mat
	flash_mat.set_shader_parameter("tint", tint)
	flash_mat.set_shader_parameter("heat", fade * (0.45 + frac * 1.3))
	flash_mat.set_shader_parameter("age", clampf(age / 1.15, 0.0, 1.0))
	flash_mat.set_shader_parameter("seed", frac * 4.0)
	var ring: MeshInstance3D = node.ring.node
	var wave := age * (2.2 + frac * 4.0)
	ring.rotation.x = PI * 0.5
	ring.scale = Vector3.ONE * punch * (0.35 + wave)
	ring.visible = style in ["coil", "boss_patrol"] or (frac > 0.28 and style not in ["lance", "scrape", "screen"])
	var ring_mat: ShaderMaterial = node.ring.mat
	ring_mat.set_shader_parameter("tint", tint.lerp(Color("fff4dd"), 0.25))
	ring_mat.set_shader_parameter("heat", fade * (0.2 + frac * 0.8))
	ring_mat.set_shader_parameter("seed", frac * 5.0)
	var puff: MeshInstance3D = node.puff.node
	puff.position = Vector3(0, age * (3.0 + frac * 8.0), 0)
	_face(puff, cam)
	puff.scale = Vector3.ONE * punch * (0.3 + age * 1.4)
	puff.visible = style in ["scrape", "raider", "boss_raider"] or frac > 0.3
	var puff_mat: ShaderMaterial = node.puff.mat
	puff_mat.set_shader_parameter("tint", tint)
	puff_mat.set_shader_parameter("heat", fade)
	puff_mat.set_shader_parameter("age", clampf(age / 1.15, 0.0, 1.0))
	puff_mat.set_shader_parameter("seed", 0.6)
	var shown := clampi(int(ceil(2.0 + frac * 6.0)), 2, 7)
	var i := 0
	for spark in node.sparks:
		var ang := TAU * float(i) / 7.0
		var dist := punch * (0.55 + age * (1.8 + frac * 2.4))
		var dir := Vector3(cos(ang), sin(float(i) * 1.3) * 0.28, sin(ang))
		if style == "lance":
			dir = Vector3((float(i) - 3.0) * 0.18, sin(ang) * 0.08, 1.0)
		elif style == "sponson":
			dir = Vector3(-1.0 if i < 3 else 1.0, sin(ang) * 0.2, cos(ang) * 0.4)
		elif style == "coil":
			dir = Vector3(cos(ang), 0.08, sin(ang))
		elif style == "scrape":
			dir = Vector3(cos(ang) * 0.4, 0.15, sin(ang) * 0.4)
		var mote: MeshInstance3D = spark.node
		mote.visible = i < shown
		_aim_streak(mote, dir, dist * (0.45 + frac * 0.5) * fade, 0.12 + frac * 0.55)
		var mat: ShaderMaterial = spark.mat
		mat.set_shader_parameter("tint", tint.lerp(Color("fff6e0"), 0.35))
		mat.set_shader_parameter("heat", fade * (0.55 + frac * 1.2))
		i += 1


func _bolt_mat(tint: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = bolt_shader
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("heat", 1.0)
	return mat


func _emissive(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.8
	return mat
