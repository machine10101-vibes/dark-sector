extends RefCounted

## Imported hull coordinates. Utility sockets on the Anvil mirror across
## the spine. The other two sockets serve Plate and Hangar respectively.
const SOCKETS := {
	"anvil":[Vector3(-4,10.12,11.6),Vector3(-16,10.12,11.6),Vector3(8,10.12,11.6)],
	"kestrel":[Vector3(9,4.7,-8),Vector3(8,4.7,8.6),Vector3(-9,6.36,9.25)],
	"vesper":[Vector3(-15,4.7,0),Vector3(-27,4.37,0),Vector3(38,3.84,0)],
}
const SOCKET := {"signal_vane":0,"hold_net":0,"screen_projector":1,"ready_rack":2,"rust_relic":2}
const Parts := preload("res://surface/parts.gd")
const DARK := "192432"
const EDGE := "899cac"
const WHITE := "e4dfca"
const BRASS := "ce823a"
const HOT := "ff6b171b"
const ICE := "32dcff26"
var cache := {}


func mount(ship: MeshInstance3D, hull: String, modules: Array) -> void:
	if not hull in SOCKETS:
		return
	var utility := 0
	for id in modules:
		if not id in SOCKET:
			continue
		if not cache.has(id):
			cache[id] = _build(id)
		var item := MeshInstance3D.new()
		item.mesh = cache[id]
		item.name = id
		item.position = SOCKETS[hull][SOCKET[id]]
		if SOCKET[id] == 0:
			if utility > 0:
				item.position.z *= -1.
			utility += 1
		if hull != "anvil":
			item.scale = Vector3.ONE * (.73 if hull == "vesper" else .84)
		ship.add_child(item)


func _build(id: String) -> ArrayMesh:
	var m := Parts.new(true)
	m.box(Vector3(0,-1.1,0),Vector3(7.3,3.1,5.6),DARK)
	m.box(Vector3(0,.48,0),Vector3(8.6,.69,6.9),EDGE)
	m.box(Vector3(0,.85,0),Vector3(8.2,.48,6.4),DARK)
	for s in [-1.,1.]:
		m.box(Vector3(0,1,s*3.17),Vector3(8.2,.52,.41),BRASS)
		for i in 6:
			m.box(Vector3(i*1.4-3.5,.49,s*3.48),Vector3(.86,.33,.13),ICE if i in [0,5] else DARK)
	match id:
		"screen_projector": _projector(m)
		"signal_vane": _receiver(m)
		"hold_net": _freight(m)
		"ready_rack": _rack(m)
		"rust_relic": _loom(m)
	return m.draft.commit()


func _projector(m) -> void:
	var c := Vector3(0,4.23,0)
	for z in [-1.28,1.28]:
		var p := c+Vector3(0,0,z)
		for i in 32:
			var a := TAU*i/32
			var ray := Vector3(cos(a),sin(a),0)
			var rot := Vector3(0,0,a)
			m.box(p+ray*3.23,Vector3(.65,.67,.77),EDGE if i%4 else BRASS,rot)
			m.box(p+ray*2.84,Vector3(.17,.55,.61),ICE,rot)
			m.box(p+ray*3.2,Vector3(.32,.54,.82),DARK if i%4 else ICE,rot)
			if i%8 == 0:
				m.pipe(p+ray*2.8,p+ray*.94,.18,BRASS)
		m.pipe(p-Vector3(0,0,.43),p+Vector3(0,0,.43),2.09,DARK)
		m.pipe(p-Vector3(0,0,.47),p+Vector3(0,0,.47),1.74,EDGE)
	m.pipe(c-Vector3(0,0,1.8),c+Vector3(0,0,1.8),1.18,ICE)
	for x in [-3.27,3.27]:
		m.box(Vector3(x,1.96,0),Vector3(1.28,1.92,4.6),EDGE)
		m.box(Vector3(x,2.94,0),Vector3(.65,.11,3.9),ICE)


func _receiver(m) -> void:
	m.pipe(Vector3.UP,Vector3.UP*1.78,5.3,BRASS)
	m.pipe(Vector3.UP*1.78,Vector3.UP*2.1,4.6,DARK)
	var center := Vector3(0,3.76,0)
	m.pipe(Vector3.UP*2.,center,2.4,EDGE)
	var tilt := Basis(Vector3.RIGHT,.81)
	var focus := center + tilt.y*4.24
	for i in 24:
		var a := TAU*i/24
		var ray := tilt*Vector3(cos(a),0,sin(a))
		for j in 3:
			var r := 1.05+j*1.13
			var pos := center+ray*r+tilt.y*(r*r*.107)
			var rot := tilt*Basis(Vector3.UP,-a)*Basis(Vector3.BACK,atan(.214*r))
			m.box(pos,Vector3(1.43,.22,r*.262),WHITE if i%6 else BRASS,rot.get_euler())
		var lip := center+ray*3.92+tilt.y*1.63
		m.pipe(center-tilt.y*.33,lip,.17,DARK)
		if i%6 == 0:
			m.pipe(lip,focus,.118,EDGE)
	m.pipe(focus-tilt.y*.55,focus+tilt.y*.36,1.06,BRASS)
	m.pipe(focus+tilt.y*.36,focus+tilt.y*.72,.63,HOT)
	for x in [-3.41,3.41]:
		var p := Vector3(x,1.,-2.51)
		m.pipe(p,p+Vector3.UP*5,.17,EDGE)
		m.oval(p+Vector3.UP*5,Vector3.ONE*.43,HOT)


func _freight(m) -> void:
	for x in [-2.48,0.,2.48]:
		for z in [-1.41,1.41]:
			var p := Vector3(x,2.64,z)
			m.box(p,Vector3(2.34,3,2.68),"bb5222" if x else BRASS)
			m.box(p+Vector3.UP*1.48,Vector3(2.41,.28,2.73),WHITE)
			for i in 4:
				m.box(p+Vector3(i*.5-.75,0,0),Vector3(.23,2.52,2.77),BRASS)
	for s in [-1.,1.]:
		for i in 5:
			var a := Vector3(i*1.49-3.61,4.35,-2.8*s)
			var b := a+Vector3(1.25,0,5.6*s)
			m.pipe(a,b,.17,DARK)
			m.pipe(a,a+Vector3(0,-3.2,-.32*s),.17,DARK)
			m.pipe(b,b+Vector3(0,-3.2,.32*s),.17,DARK)
		m.box(Vector3(s*3.87,2.6,0),Vector3(.38,3.5,5.76),EDGE)
		for i in 4:
			m.box(Vector3(s*4.08,2.62,i*1.37-2.),Vector3(.13,2.86,1.03),DARK)


func _rack(m) -> void:
	for x in [-2.7,1.5]:
		m.box(Vector3(x,2.12,0),Vector3(.64,2.2,5.96),EDGE)
	for i in 4:
		var p := Vector3(-3.8,2.5,1.5*i-2.25)
		var d := Vector3(1,.27,0)
		m.pipe(p,p+d*6,1.21,WHITE)
		m.pipe(p+d*5.25,p+d*5.59,1.28,BRASS)
		m.pipe(p-d*.19,p+d*.86,1.36,DARK)
		m.pipe(p-d*.26,p-d*.19,.89,HOT)
		for j in 6:
			m.pipe(p+d*(6+j*.29),p+d*(6.31+j*.29),1.21-j*.19,"be4226" if j<4 else WHITE)
		for side in [-1.,1.]:
			m.box(p+d*.87+Vector3.UP*side*.69,Vector3(1.57,.43,.13),EDGE,Vector3(0,0,.27))
	for z in [-3.14,3.14]:
		m.box(Vector3(0,2.19,z),Vector3(7.83,.81,.31),DARK,Vector3(0,0,.27))
		m.box(Vector3(0,2.19,z*1.061),Vector3(6.6,.18,.12),HOT,Vector3(0,0,.27))


func _loom(m) -> void:
	for x in [-2.12,2.12]:
		var p := Vector3(x,3.34,0)
		m.pipe(p-Vector3(0,0,3.5),p+Vector3(0,0,3.5),2.78,"6e3527")
		for i in 7:
			var hub := p+Vector3(0,0,i-3)
			m.pipe(hub-Vector3(0,0,.31),hub+Vector3(0,0,.31),3.39,BRASS)
			for j in 10:
				var a := TAU*j/10+i*.32
				m.box(hub+Vector3(cos(a),sin(a),0)*1.79,Vector3(.67,.69,.63),EDGE,Vector3(0,0,a+.36))
		for side in [-1.,1.]:
			var cap := p+Vector3(0,0,side*3.44)
			var dir := Vector3(0,0,side)
			m.pipe(cap,cap+dir*.22,2.39,DARK)
			m.pipe(cap+dir*.22,cap+dir*.31,1.65,HOT)
			m.pipe(cap+dir*.31,cap+dir*.41,.98,DARK)
			m.box(cap-Vector3.UP*1.63,Vector3(1.88,2,.52),BRASS)
