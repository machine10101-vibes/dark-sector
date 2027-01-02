extends RefCounted

## Shared by the orbital homestead and the field guide. Each assembly is
## batched into one mesh and keeps the original base at y=0.
const Parts := preload("res://surface/parts.gd")
const IDS := ["claim_core","ember_kale","lamp_lichen","glasswheat","rime_reed"]
static var cache := {}


static func get_mesh(id: String) -> Mesh:
	if not cache.has(id):
		var m := Parts.new()
		match id:
			"claim_core": _reactor(m)
			"ember_kale": _rosette(m)
			"lamp_lichen": _lichen(m)
			"glasswheat": _stalks(m,false)
			"rime_reed": _stalks(m,true)
		cache[id] = m.draft.commit()
	return cache[id]


static func _reactor(m) -> void:
	var armor := "455970"
	var steel := "94adbd"
	var copper := "bc6421"
	var glow := "ffae4222"
	var basalt := "172434"
	for layer in [
		[0.,.46,7.64,basalt],[.46,.62,7.18,steel],[.62,1.,6.55,armor],
		[1.,1.28,6.32,copper],[1.28,1.43,5.84,glow],[1.43,4.28,4.54,basalt],
		[4.28,4.44,5.14,glow],[4.44,4.84,5.85,armor],[4.84,5.02,5.51,steel],
		[5.02,5.37,4.25,basalt],[5.37,5.55,3.74,copper],[5.55,5.71,3.23,armor],
		[5.71,5.76,2.52,"5ee9ff30"],[5.76,5.89,1.94,basalt],[5.89,5.92,1.34,"92faff16"]]:
		m.pipe(Vector3.UP*layer[0],Vector3.UP*layer[1],layer[2],layer[3])
	for row in 6:
		var p := Vector3.UP*(1.59+.44*row)
		m.pipe(p,p+Vector3.UP*.31,4.82,glow if row%2 else "ed6e2522")
	for i in 16:
		var a := TAU*i/16.
		var d := Vector3(sin(a),0,cos(a))
		var rot := Vector3(0,a,0)
		m.box(d*3.51+Vector3.UP*.44,Vector3(1.24,.78,.86),armor if i%2 else steel,rot)
		m.box(d*3.96+Vector3.UP*.48,Vector3(.68,.28,.05),basalt,rot)
		m.box(d*3.99+Vector3.UP*.48,Vector3(.41,.1,.035),glow,rot)
		m.box(d*2.53+Vector3.UP*4.7,Vector3(.89,.6,.91),steel if i%2 else armor,rot)
		m.box(d*2.48+Vector3.UP*5.01,Vector3(.47,.05,.49),basalt,rot)
		m.box(d*1.26+Vector3.UP*5.69,Vector3(.21,.19,.67),steel,rot)
		if i%2: continue
		m.box(d*2.55+Vector3.UP*2.91,Vector3(.54,3.09,.44),basalt,rot)
		m.box(d*2.79+Vector3.UP*2.97,Vector3(.36,2.54,.13),steel,rot)
		for y in [1.72,3.98]:
			m.box(d*2.82+Vector3.UP*y,Vector3(.63,.5,.3),copper,rot)
		m.pipe(d*3.58+Vector3.UP*.71,d*2.85+Vector3.UP*2.,.38,armor)
		m.box(d*2.89+Vector3.UP*3.1,Vector3(.13,.73,.09),"7deaff22",rot)


static func _rosette(m) -> void:
	# The outer blades lean outwards while the new leaves cup the heart.
	m.pipe(Vector3.ZERO,Vector3.UP*2.5,.65,"812e22")
	for i in 24:
		var age := i/24.
		var a := i*2.39996
		var start := Vector3.UP*(.12+age*2.16)
		var bend := 1.08-age*.97
		var length := 4.76-1.43*age
		var tilt := Vector3(bend,a,0.)
		var ink: String = ["205246","306a38","57842d","aabd36"][i/6]
		m.leaf(start,2.56-1.4*age,length,ink,tilt)
		var last := start
		for j in range(1,7):
			var t := j/6.
			var p := start+Basis.from_euler(tilt)*Vector3(0,t,.49*t*t-.18*t)*length
			m.pipe(last,p,.136-.082*t,"ed692e90" if j<5 else "ffb1485a")
			if j in [2,3,4]:
				for side in [-1.,1.]:
					var branch := Basis.from_euler(tilt)*Vector3(side*.57*(1.-.44*age),.48,.32*t+.05)
					m.pipe(p,p+branch,.053,"f29e41")
			last = p
	for i in 9:
		var a := i*TAU/9.
		m.crystal(Vector3.UP*2.3,Vector3(.71,3.84-i*.12,.63),"fd752f70",Vector3(.32,a,0.))


static func _lichen(m) -> void:
	for i in 20:
		var a := i*2.39996
		var d := Vector3(sin(a),0,cos(a))
		m.leaf(d*.21,1.62,3.7-.33*(i%3),["16515b","257b6a","439982"][i%3],Vector3(1.08-.16*(i%4),a,0))
	for i in 10:
		var a := i*2.39996
		var radius := sqrt(i/10.)*3.37
		var d := Vector3(sin(a),0,cos(a))
		var center := d*radius+Vector3.UP*(4.05-radius*.68+.16*sin(i*5.))
		var r := 1.35-.19*radius
		m.pipe(d*.37,center,.28,"296367")
		for k in 3:
			m.oval(center+Vector3.UP*(.12*k),Vector3(1.69+.34*k,.45,1.69+.34*k)*r,["4a2775","8540ae","dc68ec64"][k])
		m.oval(center+Vector3.UP*.36,Vector3(2.12,.42,2.12)*r,"632888")
		for j in 12:
			var theta := TAU*j/12.
			var spoke := Vector3(sin(theta),0,cos(theta))
			var p := center+spoke*(.79*r)+Vector3.UP*.51
			m.oval(p,Vector3(.16,.17,.26)*r,"f5aaff49",Vector3(.17,theta,0))
			if j%3==0:
				m.pipe(center+Vector3.UP*.39,p+Vector3.UP*.31,.05,"cb69c9")
				m.oval(p+Vector3.UP*.31,Vector3.ONE*.17,"a9ffff20")
		m.oval(center+Vector3.UP*.63,Vector3(.96,.82,.96)*r,"51ebe530")


static func _stalks(m, ice: bool) -> void:
	var stalk := "3b8aab" if ice else "ad7329"
	for i in 9:
		var a := i*2.39996
		var d := Vector3(sin(a),0,cos(a))
		var lean := sqrt(i/9.)
		var base := d*.28
		var head := d*lean*2.87+Vector3.UP*(6.62-lean*2.8+.67*sin(3.*i))
		var axis := base.direction_to(head)
		m.pipe(base,head,.17,stalk)
		for j in 3:
			var start := base.lerp(head,j*.22)
			var yaw := a+(-1. if j%2 else 1.)*(.66+.22*j)
			var tilt := Vector3(.74-.16*j,yaw,0)
			m.leaf(start,.91-.19*j,4.09-.91*j,"2587a4" if ice else "a38227",tilt)
		m.pipe(head,head+axis*2.04,.12,stalk)
		for j in 14:
			var az := a+j*2.4
			var p := head+axis*(j*.157)
			var outward := Vector3(sin(az),0,cos(az))
			if ice:
				var frost: String = ["3684ab","7bdcff","acfbff99"][j%3]
				m.crystal(p,Vector3(.41,1.22-j*.028,.42),frost,Vector3(.46,az,0.))
			else:
				var k := p+outward*.24
				m.oval(k,Vector3(.34,.82,.34),"ffbe4e" if j%3 else "e98623",Vector3(.51,az,0.))
				m.pipe(k,k+outward*.41+axis*(.78+.31*cos(j)),.035,"ffe6a38c")
		m.crystal(head+axis*1.97,Vector3(.41,1.28,.41),"c8ffff62" if ice else "ffe68c87",Vector3(.42*lean,a,0))
