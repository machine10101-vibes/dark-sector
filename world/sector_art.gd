class_name SectorArt
extends RefCounted

## Shared by the helm, title screen and cargo panels. Nodes never own textures.
static var _textures: Dictionary = {}
const Atlas := preload("res://surface/atlas.gd")


static func texture(id: String) -> Texture2D:
	var item := Atlas.find_resource(id)
	id = item.get("art",id)
	if not _textures.has(id):
		_textures[id] = load("res://world/renders/" + id + ".webp")
	return _textures[id]


# A single tiling, mipmapped noise field for the sky and close rock relief.
static func vapor() -> Texture2D:
	if not _textures.has("_vapor"):
		var noise := FastNoiseLite.new()
		noise.seed = 532
		noise.frequency = .007
		noise.fractal_octaves = 7
		var field := noise.get_seamless_image(768, 768)
		field.generate_mipmaps()
		_textures["_vapor"] = ImageTexture.create_from_image(field)
	return _textures["_vapor"]


static func ore_light(id: String, fallback: Color) -> Color:
	const LIGHT := {"iron": "ff6734", "aluminum": "28efff", "copper": "ff9955",
		"gold": "ffdb49", "shard": "b898ff", "wreck_plate": "8ae5fe", "scrap": "eab074"}
	return Color(LIGHT[id]) if LIGHT.has(id) else fallback


static func globe(radius: float) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2
	sphere.radial_segments = 144
	sphere.rings = 88
	var planet := MeshInstance3D.new()
	planet.mesh = sphere
	var air := MeshInstance3D.new()
	air.name = "Atmosphere"
	air.mesh = sphere
	air.scale = Vector3.ONE * 1.06
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	planet.add_child(air)
	return planet


static func light_globe(planet: MeshInstance3D, look: String, sunlight: Vector3) -> void:
	const COLORS := {"cinder": "ff822e", "mire": "52edce", "vellum": "54baff", "moon": "59617a"}
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://world/planet.gdshader")
	if look in Atlas.WORLDS:
		surface.set_shader_parameter("habitats",Atlas.new({"id":look}).chart().texture)
	surface.set_shader_parameter("surface_map", texture(look + "_surface"))
	surface.set_shader_parameter("grain", vapor())
	surface.set_shader_parameter("volcanic", look == "cinder")
	surface.set_shader_parameter("wet", look == "mire")
	surface.set_shader_parameter("airless", look == "moon")
	surface.set_shader_parameter("glow", Color("ff7018") if look == "cinder" else Color("ffcb77"))
	planet.material_override = surface
	var air := planet.get_node("Atmosphere") as MeshInstance3D
	air.visible = look != "moon"
	var halo := ShaderMaterial.new()
	halo.shader = preload("res://world/atmosphere.gdshader")
	air.material_override = halo
	for mat in [surface, halo]:
		mat.set_shader_parameter("sunlight", sunlight.normalized())
		mat.set_shader_parameter("atmosphere", Color(COLORS[look]))


# The planet spins within a stable ring plane. The same world-space
# normal drives the visible dust and the shadow that crosses the globe.
static func cast_rings(planet: MeshInstance3D, ring: MeshInstance3D) -> void:
	planet.material_override.set_shader_parameter("ring_axis", ring.basis.y.normalized())


# A thin annulus, separate from the rotating surface and the flight plane.
static func orbit_band(normal: Vector3, sunlight: Vector3, warm: bool) -> MeshInstance3D:
	var strip := ImmediateMesh.new()
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 161:
		var azimuth := TAU * i / 160.
		var radial := Vector3(cos(azimuth), 0, sin(azimuth))
		strip.surface_add_vertex(radial * 1.15)
		strip.surface_add_vertex(radial * 2.1)
	strip.surface_end()
	var ring := MeshInstance3D.new()
	ring.mesh = strip
	ring.quaternion = Quaternion(Vector3.UP, normal.normalized())
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://world/orbit_band.gdshader")
	paint.set_shader_parameter("dust", Color("f5ad6a") if warm else Color("71bcff"))
	paint.set_shader_parameter("sunlight", sunlight.normalized())
	ring.material_override = paint
	return ring


static func sky(ci: CanvasItem, view: Rect2, camera := Vector2.ZERO) -> void:
	var image := texture("reach")
	var ratio := view.size / image.get_size()
	var size := image.get_size() * maxf(ratio.x, ratio.y) * 1.14
	var drift := Vector2(sin(camera.x * 0.00038), sin(camera.y * 0.00038))
	var center := view.get_center() - drift * view.size * 0.06
	ci.draw_texture_rect(image, Rect2(center - size * 0.5, size), false, Color("c1cad9"))


static func star(radius: float) -> MeshInstance3D:
	var body := globe(radius)
	var corona := body.get_node("Atmosphere") as MeshInstance3D
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	corona.scale = Vector3.ONE * 2.7
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://world/photosphere.gdshader")
	var plasma := ShaderMaterial.new()
	plasma.shader = preload("res://world/solar_wind.gdshader")
	plasma.set_shader_parameter("shell", corona.scale.x)
	for mat in [surface, plasma]:
		mat.set_shader_parameter("grain", vapor())
	body.material_override = surface
	corona.material_override = plasma
	return body


# Keep fragments out of the resource and picking lists. Recreate the same
# fan of material when the high detail body returns to the camera.
static func ejecta(mesh: Mesh, rock_seed: int) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = 22
	var rng := RandomNumberGenerator.new()
	rng.seed = rock_seed
	var plane := Basis(Vector3.UP, rng.randf() * TAU)
	for i in batch.instance_count:
		var offset := Vector3(rng.randfn(), rng.randf_range(-.85,.54), 1.15 + rng.randf() * 1.57)
		if i % 3 == 0:
			offset.z *= -1.
		var spin := Basis(Vector3(1,1,1).normalized(), rng.randf() * TAU)
		var size := .015 + .092 * pow(rng.randf(), 3.)
		var shard := spin.scaled(Vector3(1.3,.69,1.) * size)
		batch.set_instance_transform(i, Transform3D(shard, plane * offset))
		batch.set_instance_color(i, Color("929bad").lerp(Color("dabda5"),rng.randf()))
	var fragments := MultiMeshInstance3D.new()
	fragments.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fragments.multimesh = batch
	return fragments
