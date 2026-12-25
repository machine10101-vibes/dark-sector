extends Node3D

# Coordinates are in the imported hull's frame (+X toward the bow).
const MOUNTS := {
	"kestrel": Vector3(24,6.,0), "vesper": Vector3(26,4.2,0),
	"anvil": Vector3(-6,8.2,0), "cutter": Vector3(19,6.2,0), "skiff": Vector3(7,4.1,0),
}
var turret := Node3D.new()
var sled := Node3D.new()
var doors: Array[MeshInstance3D] = []
var flare: MeshInstance3D
var hot := StandardMaterial3D.new()
var open := 0.
var last := -1.
var keep := 0.
var train := 0.


func _piece(parent: Node3D, at: Vector3, span: Vector3, mat: Material, drum := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = CylinderMesh.new() if drum else BoxMesh.new()
	part.material_override = mat
	part.position = at
	part.scale = span
	parent.add_child(part)
	return part


func _coat(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = .68
	mat.roughness = .31
	return mat


func build(hull: String, tint: Color) -> void:
	position = MOUNTS[hull]
	scale = Vector3.ONE * (.61 if hull == "skiff" else (.76 if hull in ["vesper","cutter"] else 1.))
	var steel := _coat(Color("9aaaba"))
	var dark := _coat(Color("243141"))
	hot.emission_enabled = true
	hot.emission = tint
	hot.albedo_color = tint
	_piece(self, Vector3.ZERO, Vector3(11.,1.3,7.), dark)
	add_child(turret)
	turret.add_child(sled)
	_piece(turret,Vector3.ZERO,Vector3(3.,.64,3.),dark,true)
	_piece(turret,Vector3(0,1,0),Vector3(2.66,.5,2.66),steel,true)
	_piece(turret,Vector3(-.6,1.9,0),Vector3(4.5,1.6,3.8),dark)
	_piece(turret,Vector3(-1,2.8,0),Vector3(2.8,.35,3.4),steel)
	_piece(turret,Vector3(-1,3.01,0),Vector3(1.9,.15,.39),hot)
	for side in [-1.,1.]:
		var lid := _piece(self,Vector3(0,.89,1.77*side),Vector3(11.,.55,3.48),steel)
		doors.append(lid)
		_piece(lid,Vector3(0,.54,.31*side),Vector3(.78,.14,.11),dark)
		_piece(turret,Vector3(.4,1.65,side*1.94),Vector3(4.7,1.84,.92),steel)
		_piece(sled,Vector3(5.4,1.94,side*.96),Vector3(9.8,.76,.72),dark)
		_piece(sled,Vector3(4.2,1.94,side*.96),Vector3(4.2,1.12,.98),steel)
		_piece(sled,Vector3(7.3,2.35,side*.96),Vector3(4.7,.15,.23),hot)
		_piece(sled,Vector3(10.4,1.94,side*.96),Vector3(1.3,.97,.93),steel)
		_piece(sled,Vector3(11.1,1.94,side*.96),Vector3(.13,.56,.56),hot)
	flare = _piece(sled,Vector3(11.8,1.94,0),Vector3.ONE,hot)
	flare.mesh = SphereMesh.new()


func sync(unit: Dictionary, clock: float, active: bool, target_angle: float, charge: float) -> void:
	var dt := clampf(clock-last,0.,.12)
	var firing := float(unit.get("flash",0.))
	if firing > .01:
		keep = clock + 1.4
		target_angle = float(unit.get("fire_angle",unit.rot))
	var up := active or keep > clock
	open = move_toward(open,1. if up else 0.,dt*1.74) if last >= 0. else float(up)
	last = clock
	var slide := smoothstep(0.,.46,open)
	doors[0].position.z = -1.77 - 2.85*slide
	doors[1].position.z = -doors[0].position.z
	turret.visible = open > .36
	turret.position.y = lerpf(-3.5,1.4,smoothstep(.36,1.,open))
	var requested := wrapf(float(unit.rot)-target_angle,-PI,PI) if up else 0.
	train = rotate_toward(train,requested,dt*5.4)
	turret.rotation.y = train * smoothstep(.56,1.,open)
	sled.position.x = -1.42 * float(unit.get("recoil",0.))
	flare.visible = firing > .08
	flare.scale = Vector3(4.2,1.2,2.5) * maxf(.01,firing)
	hot.emission_energy_multiplier = 1.4 + charge*6. + firing*3.
