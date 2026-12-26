extends Node3D

## A moving patch of the landing terrain. Keep positions near the origin and
## reuse the same one-metre samples while the camera moves across a tile.
const Atlas := preload("res://surface/atlas.gd")
const Grove := preload("res://surface/grove.gd")
const Yard := preload("res://surface/yard.gd")
const GRID := 96
const TILE := 32
var atlas: Atlas
var grove := Grove.new()
var ground := MeshInstance3D.new()
var cover := {}
var offset := Vector2.ZERO
var origin := Vector2.INF
var step := 0.
var tilt := 0.
var target_height := 0.
var soil := ShaderMaterial.new()
var indices := PackedInt32Array()


func _init() -> void:
	add_child(ground)
	soil.shader = preload("res://surface/soil.gdshader")
	soil.set_shader_parameter("grain", SectorArt.vapor())
	soil.set_shader_parameter("survey", true)
	soil.set_shader_parameter("walker", Vector2(1e6,1e6))
	ground.material_override = soil
	for z in GRID:
		for x in GRID:
			var i := z*(GRID+1)+x
			indices.append_array([i,i+1,i+GRID+1,i+1,i+GRID+2,i+GRID+1])
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44., -54., 0.)
	sun.light_energy = 1.04
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)


func begin(source: Atlas, axes: Basis) -> void:
	atlas = source
	atlas.center = axes.z
	atlas.east = axes.x
	atlas.north = axes.y
	offset = Vector2.ZERO
	step = 0.
	_clear_cover()
	var palette: Array = Yard.PALETTE[atlas.site]
	soil.set_shader_parameter("dust", Color(palette[0]))
	soil.set_shader_parameter("mineral", Color(palette[1]))
	soil.set_shader_parameter("hot", atlas.site == "cinder")
	soil.set_shader_parameter("wet", atlas.site == "mire")


func height(p: Vector2) -> float:
	var n := atlas.point(p)
	return atlas.elevation(n, Atlas.weights(atlas.field(n)))


func _clear_cover() -> void:
	for tile in cover.values():
		tile.queue_free()
	cover.clear()


func _mesh() -> void:
	# One extra row on every edge for seamless central difference normals.
	var stride := GRID+3
	var heights := PackedFloat32Array()
	var blends := PackedColorArray()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	for z in range(-1,GRID+2):
		for x in range(-1,GRID+2):
			var p := origin + Vector2(x-GRID/2,z-GRID/2)*step
			var n := atlas.point(p)
			var w := Atlas.weights(atlas.field(n))
			var h := atlas.elevation(n,w)
			heights.append(h)
			if x >= 0 and z >= 0 and x <= GRID and z <= GRID:
				verts.append(Vector3(p.x,h,p.y))
				blends.append(w)
	for z in GRID+1:
		for x in GRID+1:
			var i := (z+1)*stride+x+1
			normals.append(Vector3(heights[i-1]-heights[i+1],2.*step,heights[i-stride]-heights[i+stride]).normalized())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = blends
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	ground.mesh = mesh


func _tile(key: Vector2i) -> void:
	# Preview the same habitat meshes as an expedition, without spawning a
	# player, touching inventory or clearing a landing pad under the cursor.
	var tile := Node3D.new()
	add_child(tile)
	cover[key] = tile
	var middle := Vector2(key)*TILE
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([atlas.site,Vector3i((atlas.point(middle)*atlas.radius/8.).round())])
	var primary: String = atlas.biome(middle).id
	for low in [false,true]:
		if low and not Grove.COVER.has(primary):
			continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = grove._mesh(atlas.site,primary,low)
		batch.instance_count = 122 if low else Grove.SPACING[primary]
		for i in batch.instance_count:
			var p := middle + Vector2(rng.randf()-.5,rng.randf()-.5)*TILE
			var scale_factor := rng.randf_range(.62,1.25)
			var pose := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale_factor)
			batch.set_instance_transform(i, Transform3D(pose,Vector3(p.x,height(p)-(.05 if low else .19),p.y)))
		var plants := MultiMeshInstance3D.new()
		plants.multimesh = batch
		plants.material_override = grove.organic
		if low:
			plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.add_child(plants)


func refresh(camera: Camera3D, width: float, aspect: float) -> void:
	var longest := maxf(width,width/aspect)
	var spacing := maxf(1.,pow(2.,ceil(log(longest/60.)/log(2.))))
	var margin := GRID*.5*spacing-longest*.60-7.
	if spacing != step or offset.distance_to(origin) > margin:
		step = spacing
		origin = offset.snapped(Vector2.ONE*step)
		_mesh()
	if longest <= 60.:
		var key := Vector2i((offset/TILE).round())
		for old in cover.keys():
			if (old-key).length_squared() > 2:
				cover[old].queue_free()
				cover.erase(old)
		for z in range(-1,2):
			for x in range(-1,2):
				var next := key+Vector2i(x,z)
				if not cover.has(next):
					_tile(next)
	else:
		_clear_cover()
	tilt = .53*(1.-smoothstep(28.,125.,longest))
	target_height = height(offset)
	camera.basis = Basis(Vector3.RIGHT,tilt-PI*.5)
	camera.position = Vector3(offset.x,target_height,offset.y)+camera.basis.z*150.
	camera.set_orthogonal(width/aspect,.1,350.)
