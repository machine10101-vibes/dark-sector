extends Node3D

## Capital hulls share the fleet's painted sections. Layouts are in a
## 100-metre frame (+X forward), scaled once to the encounter's hit radius.
const LAYOUTS := [
	# Spine, outer hull, fore offset, beam, sweep, reactor radius
	["anvil", "skiff_18", -20, 52, 0.22, 25],
	["cutter", "vesper", 18, 56, -0.28, 28],
	["kestrel", "skiff", -38, 36, 0.42, 18],
	["vesper", "cutter_53", 6, 66, 0.00, 34],
	["anvil", "anvil", 0, 63, 0.00, 78],
	["cutter_53", "kestrel", -25, 58, 0.56, 46],
	["skiff_19", "cutter", 38, 58, -0.44, 42],
	["kestrel", "skiff_19", 12, 64, 0.60, 32],
	["cutter", "anvil", -28, 66, 0.30, 68],
	["anvil", "kestrel", 14, 67, -0.26, 84],
]

var glow := StandardMaterial3D.new()
var rotor := Node3D.new()
var core: MeshInstance3D


func build(stage, rank: int, tint: Color, wreck: bool) -> void:
	var layout: Array = LAYOUTS[rank - 1]
	var armor := StandardMaterial3D.new()
	armor.albedo_color = Color("46516b")
	armor.metallic = 0.65
	armor.roughness = 0.44
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = tint
	glow.emission_enabled = true
	glow.emission = tint
	var spine: MeshInstance3D = stage._instance(self, stage.model(layout[0]))
	spine.scale = Vector3(178, 52, 77) / spine.mesh.get_aabb().size
	spine.position.x = -spine.mesh.get_aabb().get_center().x * spine.scale.x
	var beam := float(layout[3])
	_block(self, Vector3(layout[2], 0, 0), Vector3(52, 14, beam * 2), armor)
	for side in [-1, 1]:
		var pod: MeshInstance3D = stage._instance(self, stage.model(layout[1]), Vector3(layout[2], 0, beam * side))
		pod.scale = Vector3(104, 32, 44) / pod.mesh.get_aabb().size
		pod.rotation.y = float(layout[4]) * side
		_block(self, Vector3(layout[2], 11, 46 * side), Vector3(32, 4, 30), armor)
		for stripe in 3:
			_block(self, Vector3(layout[2] + (stripe - 1) * 8, 14, 46 * side), Vector3(3, 2, 25), glow)
		if rank >= 6:
			var prow: MeshInstance3D = stage._instance(self, stage.model("lance"), Vector3(6, 9, side * 31), 1.2)
			prow.rotation.y = side * 0.08
		if rank >= 9:
			stage._instance(self, stage.model("skiff_18"), Vector3(-41, 17, side * 38), 1.7)
	add_child(rotor)
	rotor.position.y = 22
	var r := float(layout[5])
	for band in 2:
		var ring := TorusMesh.new()
		ring.outer_radius = r + band * 5
		ring.inner_radius = ring.outer_radius - (5 if band == 0 else 1.6)
		ring.material = armor if band == 0 else glow
		stage._instance(rotor, ring)
	for i in 4 + rank:
		var angle := i * TAU / (4 + rank)
		var tile := _block(rotor, Vector3(cos(angle), 0, sin(angle)) * r, Vector3(12, 7, 8), armor)
		tile.rotation.y = -angle
		_block(tile, Vector3.UP * 4, Vector3(8, 1.5, 3), glow)
	core = stage._instance(self, stage.muzzle, Vector3(0, 24, 0), 11)
	core.material_override = glow
	if wreck:
		for part in find_children("*", "MeshInstance3D", true, false):
			part.material_override = stage.soot
		core.hide()


func _block(parent: Node3D, at: Vector3, dimensions: Vector3, paint: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh.material = paint
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part


func sync(unit: Dictionary, time: float, wreck: bool) -> void:
	position = Vector3(unit.pos.x, 0, unit.pos.y)
	rotation = Vector3(0, -unit.rot, 0.54 if wreck else 0.0)
	scale = Vector3.ONE * unit.radius / 100.0
	if wreck:
		return
	var charging: bool = unit.ai.charge > 0
	rotor.rotation.y = time * (0.8 if unit.hp < unit.max_hp * 0.5 else 0.3)
	glow.emission_energy_multiplier = 1.6 + sin(time * 18) if charging else 0.2
	core.scale = Vector3.ONE * (10 + 5 * unit.flash + (5 if charging else 0))
