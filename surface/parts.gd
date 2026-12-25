extends RefCounted
## Batch the hard-surface pieces into a single indexed mesh per moving part.
static var primitives := {}
static var finish: ShaderMaterial
var draft := SurfaceTool.new()
var offset := 0


func _init() -> void:
	draft.begin(Mesh.PRIMITIVE_TRIANGLES)
	if finish == null:
		finish = ShaderMaterial.new()
		finish.shader = preload("res://surface/metal.gdshader")
		finish.set_shader_parameter("grain",SectorArt.vapor())
	draft.set_material(finish)


func _piece(kind: String, p: Vector3, size: Vector3, ink: String, basis: Basis) -> void:
	if not primitives.has(kind):
		var spec: PrimitiveMesh
		if kind == "box":
			spec = BoxMesh.new()
		elif kind in ["oval","rock"]:
			spec = SphereMesh.new()
			spec.radial_segments = 8 if kind == "rock" else 12
			spec.rings = 4 if kind == "rock" else 7
		else:
			spec = CylinderMesh.new()
			spec.height = 1.
			spec.radial_segments = 8
			spec.rings = 0
		var geometry := spec.get_mesh_arrays()
		if kind == "rock":
			var vertices: PackedVector3Array = geometry[Mesh.ARRAY_VERTEX]
			for j in vertices.size():
				var v := vertices[j]
				vertices[j] *= .87+.23*sin(v.dot(Vector3(32,16,9)))
			geometry[Mesh.ARRAY_VERTEX] = vertices
		primitives[kind] = geometry
	var arrays: Array = primitives[kind]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var color := Color(ink).srgb_to_linear()
	draft.set_color(color)
	for i in verts.size():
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
