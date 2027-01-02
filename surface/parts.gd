extends RefCounted
## Batch the hard-surface pieces into a single indexed mesh per moving part.
static var primitives := {}
static var finish: ShaderMaterial
var draft := SurfaceTool.new()
var offset := 0
var hide_type := 0
var precision := false


func _init(detailed := false) -> void:
	precision = detailed
	draft.begin(Mesh.PRIMITIVE_TRIANGLES)
	if finish == null:
		finish = ShaderMaterial.new()
		finish.shader = preload("res://surface/metal.gdshader")
		finish.set_shader_parameter("grain",SectorArt.vapor())
	draft.set_material(finish)


func _piece(kind: String, p: Vector3, size: Vector3, ink: String, basis: Basis) -> void:
	if kind in ["leaf","reed","crystal"] and not primitives.has(kind):
		primitives[kind] = _profile(kind)
	# Keep foliage and distant scatter on the inexpensive primitive cache.
	var key := kind+"_fine" if precision else kind
	if kind in ["leaf","reed","crystal"]:
		key = kind
	if not primitives.has(key):
		var spec: PrimitiveMesh
		if kind == "box":
			spec = BoxMesh.new()
			if precision:
				spec.subdivide_width = 2
				spec.subdivide_depth = 2
				spec.subdivide_height = 2
		elif kind in ["oval","rock"]:
			spec = SphereMesh.new()
			spec.radial_segments = 8 if kind == "rock" else (24 if precision else 12)
			spec.rings = 4 if kind == "rock" else (13 if precision else 7)
		else:
			spec = CylinderMesh.new()
			spec.height = 1.
			spec.radial_segments = 20 if precision else 8
			spec.rings = 0
		var geometry := spec.get_mesh_arrays()
		if kind == "rock":
			var vertices: PackedVector3Array = geometry[Mesh.ARRAY_VERTEX]
			for j in vertices.size():
				var v := vertices[j]
				vertices[j] *= .87+.23*sin(v.dot(Vector3(32,16,9)))
			geometry[Mesh.ARRAY_VERTEX] = vertices
		if precision and kind=="box":
			# Offset the six grids onto a rounded cuboid. Adjacent faces meet
			# at matching vertices and share a continuous highlight.
			var points: PackedVector3Array = geometry[Mesh.ARRAY_VERTEX]
			var axes: PackedVector3Array = geometry[Mesh.ARRAY_NORMAL]
			for j in points.size():
				var corner := points[j].sign()*.435
				var normal := Vector3.ZERO
				for axis in 3:
					if absf(points[j][axis])>.49:
						normal[axis] = signf(points[j][axis])
				axes[j] = normal.normalized()
				points[j] = corner+axes[j]*.065
			geometry[Mesh.ARRAY_VERTEX] = points
			geometry[Mesh.ARRAY_NORMAL] = axes
		primitives[key] = geometry
	var arrays: Array = primitives[key]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var color := Color(ink).srgb_to_linear()
	draft.set_color(color)
	draft.set_uv2(Vector2({"rock":1,"leaf":2,"reed":2,"crystal":3}.get(kind,0),-1 if kind=="box" else hide_type))
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in verts.size():
		draft.set_uv(uv[i])
		draft.set_normal((basis*(normals[i]/size)).normalized())
		draft.add_vertex(p+basis*(verts[i]*size))
	for index in arrays[Mesh.ARRAY_INDEX]:
		draft.add_index(offset+index)
	offset += verts.size()


func box(p: Vector3, size: Vector3, ink: String, rot := Vector3.ZERO) -> void:
	_piece("box",p,size,ink,Basis.from_euler(rot))


func oval(p: Vector3, size: Vector3, ink: String, rot := Vector3.ZERO) -> void:
	_piece("oval",p,size,ink,Basis.from_euler(rot))


func rock(p: Vector3, size: Vector3, ink: String, rot: Vector3) -> void:
	_piece("rock",p,size,ink,Basis.from_euler(rot))


func pipe(a: Vector3, b: Vector3, diameter: float, ink: String) -> void:
	_piece("pipe",(a+b)*.5,Vector3(diameter,a.distance_to(b),diameter),ink,
		Basis(Quaternion(Vector3.UP,a.direction_to(b))))


func build(parent: Node, at := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = draft.commit()
	parent.add_child(node)
	node.position = at
	return node


# Cached curved blades and split prism faces share the tile's draw call.
# UV2.x selects the finish. Keep both leaf faces lit with opposing normals.
static func _profile(kind: String) -> Array:
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade := kind != "crystal"
	var rows := 5 if kind == "leaf" else 2
	var columns := (1 if kind == "reed" else 2) if blade else 6
	for j in rows:
		for i in columns:
			var points := PackedVector3Array()
			var coords := PackedVector2Array()
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var u := float(i+corner.x)/columns
				var v := float(j+corner.y)/rows
				coords.append(Vector2(u,v))
				if blade:
					var width := .035+.95*pow(maxf(0.,sin(PI*v)),.73)
					points.append(Vector3((u-.5)*width,v,.49*v*v-.18*v+.12*absf(u-.5)*width))
				else:
					var a := TAU*u
					var radius: float = [.48,.42,0.][j+corner.y]
					points.append(Vector3(cos(a)*radius+.13*v,v,sin(a)*radius))
			for face in ([1,-1] if blade else [1]):
				var tip := not blade and j == rows-1
				for index in ([0,1,2] if tip else [0,1,2,0,2,3]):
					var k: int = index if face == 1 else 3-index
					shape.set_uv(coords[k])
					shape.add_vertex(points[k])
	shape.generate_normals()
	shape.index()
	return shape.commit_to_arrays()


func leaf(p: Vector3, width: float, length: float, ink: String, rot: Vector3) -> void:
	_piece("leaf",p,Vector3(width,length,length),ink,Basis.from_euler(rot))


func reed(p: Vector3, length: float, rot: Vector3, ink := "84a74c") -> void:
	_piece("reed",p,Vector3(.18*length,length,length),ink,Basis.from_euler(rot))


func crystal(p: Vector3, size: Vector3, ink: String, rot: Vector3) -> void:
	_piece("crystal",p,size,ink,Basis.from_euler(rot))
