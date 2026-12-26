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
	position = MOUNTS.get(hull,Vector3.ZERO)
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
		var tracks := preload("res://surface/parts.gd").new(true)
		for j in 5:
			tracks.box(Vector3(-.4+j*.2,.51,0),Vector3(.189,.11,.425),"56687a")
			tracks.box(Vector3(-.4+j*.2,.579,0),Vector3(.157,.038,.384),"8795a7")
			tracks.box(Vector3(-.4+j*.2,.53,-.391*side),Vector3(.14,.071,.081),"e69541")
		tracks.build(lid)
		_piece(lid,Vector3(0,.54,.31*side),Vector3(.78,.14,.11),dark)
		_piece(turret,Vector3(.4,1.65,side*1.94),Vector3(4.7,1.84,.92),steel)
		_piece(sled,Vector3(5.4,1.94,side*.96),Vector3(9.8,.76,.72),dark)
		_piece(sled,Vector3(4.2,1.94,side*.96),Vector3(4.2,1.12,.98),steel)
		_piece(sled,Vector3(7.3,2.35,side*.96),Vector3(4.7,.15,.23),hot)
		_piece(sled,Vector3(10.4,1.94,side*.96),Vector3(1.3,.97,.93),steel)
		_piece(sled,Vector3(11.1,1.94,side*.96),Vector3(.13,.56,.56),hot)
	# Keep the barrel sleeves and breech plumbing on their moving parents.
	var ribs := preload("res://surface/parts.gd").new(true)
	var breech := preload("res://surface/parts.gd").new(true)
	for s in [-1.,1.]:
		var z: float = s*.96
		for j in 7:
			var x := 2.46+j*.56
			ribs.box(Vector3(x,1.94,z),Vector3(.14,1.23,1.09),"414e5c")
		for j in 3:
			ribs.box(Vector3(9.98+j*.34,1.94,z),Vector3(.17,1.05,1.),"28394a")
		ribs.pipe(Vector3(2.13,1.86,z*1.68),Vector3(6.7,1.86,z*1.68),.21,"c58049")
		breech.pipe(Vector3(-1,1.85,z*2.39),Vector3(-1,1.85,z*2.79),1.42,"253344")
		breech.pipe(Vector3(-1,1.85,z*2.79),Vector3(-1,1.85,z*2.88),.85,"c2834f")
		for j in 6:
			breech.box(Vector3(-1.6+.52*j,2.6,2*s),Vector3(.28,.22,.64),"435465")
		# Recoil buffers, bored muzzle collars and an offset targeting scope.
		for x in [2.2,5.94,6.48]:
			ribs.pipe(Vector3(x,1.86,z*1.68),Vector3(x+.19,1.86,z*1.68),.38,"b4c4d0")
		for j in 8:
			var a := j*TAU/8
			var v := Vector3(10.97,1.94+cos(a)*.519,z+sin(a)*.519)
			ribs.pipe(v,v+Vector3.RIGHT*.18,.105,"e1b16f")
		ribs.pipe(Vector3(10.87,1.94,z),Vector3(11.09,1.94,z),1.16,"354454")
		ribs.pipe(Vector3(11.09,1.94,z),Vector3(11.12,1.94,z),.87,"090f18")
		breech.pipe(Vector3(-2.48,2.92,z),Vector3(.54,2.92,z),.71,"425265")
		breech.pipe(Vector3(.54,2.92,z),Vector3(.68,2.92,z),.61,"b48349")
		breech.pipe(Vector3(.68,2.92,z),Vector3(.7,2.92,z),.43,"61deff69")
		for j in 5:
			breech.box(Vector3(-2.27+.29*j,2.92,z),Vector3(.12,.77,.77),"192639")
		match hull:
			"vesper","fighter":
				ribs.box(Vector3(5.3,2.67,z),Vector3(7.5,.17,.65),"d9dbdc")
				ribs.box(Vector3(5.3,2.79,z),Vector3(6.3,.09,.16),"6ff5ff5e")
				if hull=="fighter":
					breech.box(Vector3(0,2.64,s*2.56),Vector3(5.,.44,1.96),"3e7892",Vector3(0,0,-.34))
			"anvil","brood":
				breech.pipe(Vector3(-.23,1.87,s*2.31),Vector3(-.23,1.87,s*3.24),2.92,"be8435" if hull=="anvil" else "a94028")
				breech.pipe(Vector3(-.23,1.87,s*3.25),Vector3(-.23,1.87,s*3.37),2.41,"1d2939")
				for j in 8:
					var p := Vector3(cos(j*PI*.25)-.23,1.87+sin(j*PI*.25),s*3.37)
					breech.pipe(p,p+Vector3.BACK*s*.18,.36,"b7bfc6")
			"kestrel","reaver":
				for j in 5:
					var p := Vector3(4.9+j*.83,1.94,z)
					ribs.pipe(p,p+Vector3.RIGHT*.45,1.67,"a0482c" if hull=="reaver" else "8d99a5")
				if hull=="reaver":
					ribs.box(Vector3(6,2.8,z),Vector3(8,.19,.27),"ff6e2a58")
			"skiff","mite":
				for j in (4 if hull=="skiff" else 2):
					breech.box(Vector3(-1+j*.71,2.84,s*1.86),Vector3(.32,1.65,.62),"aa4129",Vector3(0,0,.51))
			"cutter","picket":
				breech.oval(Vector3(-.29,3.32,0),Vector3(2.81,1.46,2.42),"d9e4ec")
				breech.box(Vector3(1.05,3.48,0),Vector3(.2,.33,1.03),"6acdfa60")
				if hull=="picket":
					breech.pipe(Vector3(-1,2.2,1.72*s),Vector3(-2,5.9,2.54*s),.16,"84c4da")
	ribs.build(sled)
	breech.build(turret)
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
