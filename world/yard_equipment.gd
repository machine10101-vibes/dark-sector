extends RefCounted

## Imported hull coordinates. Utility sockets on the Anvil mirror across
## the spine. Remaining sockets serve Plate, Hangar, Weapon and Drive.
const SOCKETS := {
	"anvil":[Vector3(-4,10.12,11.6),Vector3(-16,10.12,11.6),Vector3(8,10.12,11.6),Vector3(11,8,-10),Vector3(-15,8,-11)],
	"kestrel":[Vector3(9,4.7,-8),Vector3(8,4.7,8.6),Vector3(-9,6.36,9.25),Vector3(15,5.8,0),Vector3(-10,5,-9)],
	"vesper":[Vector3(-15,4.7,0),Vector3(-27,4.37,0),Vector3(38,3.84,0),Vector3(16,5.4,0),Vector3(-4,4.9,0)],
}
const SOCKET := {
	"bond_plate":0, "survey_pod":0, "aegis_frame":1, "tender_bay":2, "pulse_relay":3, "vector_drive":4,
	"signal_vane":0,"hold_net":0,"screen_projector":1,"ready_rack":2,"rust_relic":2}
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
		var item := MeshInstance3D.new()
		item.mesh = mesh_for(id)
		item.name = id
		item.position = SOCKETS[hull][SOCKET[id]]
		if SOCKET[id] == 0:
			if utility > 0:
				item.position.z *= -1.
			utility += 1
		if hull != "anvil":
			item.scale = Vector3.ONE * (.73 if hull == "vesper" else .84)
		ship.add_child(item)


func mesh_for(id: String) -> ArrayMesh:
	if not cache.has(id):
		cache[id] = _build(id)
	return cache[id]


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
		"bond_plate": _armor(m)
		"pulse_relay": _relay(m)
		"aegis_frame": _aegis(m)
		"vector_drive": _drive(m)
		"survey_pod": _survey(m)
		"tender_bay": _tender(m)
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
	# Bridge the two coils with separate ceramic bus bars and an axial lens.
	for i in 12:
		var a := i*TAU/12.
		var ray := Vector3(cos(a),sin(a),0)
		var pos := c+ray*3.22
		m.box(pos,Vector3(.51,.74,2.22),WHITE if i%3 else BRASS,Vector3(0,0,a))
		m.box(pos+ray*.28,Vector3(.12,.28,1.47),ICE,Vector3(0,0,a))
		if i%3==0:
			m.box(pos,Vector3(.81,.36,3.87),DARK,Vector3(0,0,a))
	for s in [-1.,1.]:
		var axis := Vector3(0,0,s)
		m.pipe(c+axis*1.72,c+axis*1.96,1.62,BRASS)
		m.pipe(c+axis*1.95,c+axis*2.09,1.32,DARK)
		m.oval(c+axis*2.09,Vector3(.99,.99,.71),ICE)
		for x in [-3.27,3.27]:
			m.pipe(Vector3(x,1.36,2.35*s),c+axis*1.7,.24,EDGE)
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
		var b := a+TAU/24.
		var next := center+tilt*Vector3(cos(b)*3.92,1.63,sin(b)*3.92)
		m.pipe(lip,next,.32,BRASS if i%4 else ICE)
		m.pipe(center-tilt.y*.33,lip,.17,DARK)
		if i%4 == 0:
			m.pipe(center+tilt.y*.67+ray*2.52,focus-tilt.y*.82,.13,BRASS)
			m.oval(lip,Vector3.ONE*.45,EDGE)
		if i%6 == 0:
			m.pipe(lip,focus,.118,EDGE)
	m.pipe(center,center+tilt.y*.51,2.13,DARK)
	m.pipe(center+tilt.y*.51,center+tilt.y*.65,1.55,ICE)
	for i in 4:
		var collar := focus-tilt.y*(.37+i*.26)
		m.pipe(collar,collar+tilt.y*.15,1.44-i*.14,EDGE if i%2 else ICE)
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
		for x in [-2.48,0.,2.48]:
			var latch := Vector3(x,2.69,s*3.06)
			m.box(latch,Vector3(1.85,.82,.29),EDGE)
			m.box(latch+Vector3(0,0,s*.16),Vector3(1.63,.62,.17),DARK)
			for i in 4:
				m.box(latch+Vector3(i*.31-.47,0,s*.26),Vector3(.17,.3,.08),ICE if i<3 else HOT)
			m.box(Vector3(x,4.48,s*1.45),Vector3(1.77,.24,.59),BRASS)
			m.box(Vector3(x,4.62,s*1.45),Vector3(.82,.1,.36),DARK)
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
		for t in [1.32,3.95]:
			m.pipe(p+d*t,p+d*(t+.29),1.39,DARK)
			m.pipe(p+d*(t+.29),p+d*(t+.45),1.42,BRASS)
			m.box(p+d*t-Vector3.UP*.94,Vector3(.69,.92,1.41),EDGE)
		m.pipe(p+d*2.12,p+d*2.31,1.26,"963416")
		for j in 6:
			m.pipe(p+d*(6+j*.29),p+d*(6.31+j*.29),1.21-j*.19,"be4226" if j<4 else WHITE)
		for side in [-1.,1.]:
			m.box(p+d*.87+Vector3.UP*side*.69,Vector3(1.57,.43,.13),EDGE,Vector3(0,0,.27))
	for s in [-1.,1.]:
		var c := Vector3(0,2.86,s*3.12)
		m.box(c,Vector3(7.99,1.21,.41),EDGE,Vector3(0,0,.27))
		for i in 7:
			var p := c+Vector3(i-3,(i-3)*.27,s*.24)
			m.box(p,Vector3(.79,.96,.18),DARK,Vector3(0,0,.27))
			m.box(p,Vector3(.31,.71,.22),BRASS if i else ICE,Vector3(0,0,-.43))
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


func _armor(m) -> void:
	m.box(Vector3(0,1.83,0),Vector3(7.9,1.45,5.9),EDGE)
	for i in 5:
		var x := i*1.52-3.
		var p := Vector3(x,2.53+.18*(2-absf(i-2)),0)
		m.box(p,Vector3(1.45,1.28,6.14),DARK)
		m.box(p+Vector3.UP*.71,Vector3(1.36,.26,4.16),BRASS if i==2 else WHITE)
		for s in [-1.,1.]:
			var c := p+Vector3(0,.34,s*2.65)
			m.box(c,Vector3(1.38,.34,1.6),EDGE,Vector3(s*.58,0,0))
			m.box(p+Vector3(0,-.28,s*3.1),Vector3(.91,.17,.12),HOT if i==2 else ICE)
			m.pipe(p+Vector3(0,.8,s*1.66),p+Vector3(0,.96,s*1.66),.32,DARK)
	for i in 5:
		m.box(Vector3(0,3.75,i*.49-.98),Vector3(.94,.16,.22),DARK)


func _relay(m) -> void:
	m.pipe(Vector3.UP,Vector3.UP*1.83,5.7,EDGE)
	m.box(Vector3(-1.64,2.78,0),Vector3(3.8,2.22,5.16),DARK)
	for z in [-1.51,1.51]:
		var p := Vector3(0,2.9,z)
		m.pipe(p-Vector3.RIGHT,p+Vector3.RIGHT*4.51,1.5,EDGE)
		for i in 7:
			var a := p+Vector3.RIGHT*(i*.52+.21)
			m.pipe(a,a+Vector3.RIGHT*.29,1.99,BRASS if i%2==0 else ICE)
		m.pipe(p+Vector3.RIGHT*4.,p+Vector3.RIGHT*4.56,1.83,DARK)
		m.pipe(p+Vector3.RIGHT*4.55,p+Vector3.RIGHT*4.62,1.1,ICE)
		m.box(p+Vector3(-1.93,1.1,0),Vector3(3.52,.6,1.68),WHITE)
	m.box(Vector3(-1.4,4.2,0),Vector3(2.4,1.23,1.48),EDGE)
	m.box(Vector3(-.14,4.24,0),Vector3(.27,.57,1.15),HOT)

	# Recessed emitter bores with separate contact shoes and a central sight.
	for side in [-1.,1.]:
		var center := Vector3(4.63,2.9,side*1.51)
		m.pipe(center,center+Vector3.RIGHT*.12,1.43,DARK)
		m.pipe(center+Vector3.RIGHT*.12,center+Vector3.RIGHT*.17,.81,ICE)
		m.pipe(center+Vector3.RIGHT*.17,center+Vector3.RIGHT*.19,.42,"163857")
		for j in 10:
			var a := j*TAU/10.
			var v := Vector3(0,cos(a),sin(a))
			m.box(center+v*.87,Vector3(.65,.24,.33),BRASS if j%2 else EDGE,Vector3(a,0,0))
		m.pipe(Vector3(-3.62,3.,side*2.65),Vector3(2.92,3.,side*2.65),.24,BRASS)
		for j in 5:
			m.box(Vector3(j*.59-3.,4.24,side*1.65),Vector3(.25,.23,1.18),DARK)
	for i in 3:
		m.box(Vector3(.18+i*1.14,3.86,0),Vector3(.96,.21,1.31),EDGE)
		m.box(Vector3(.18+i*1.14,3.99,0),Vector3(.67,.09,.49),ICE)
	m.box(Vector3(-1.42,4.95,0),Vector3(2.94,.31,1.83),DARK)
	m.pipe(Vector3(-1.9,5.,0),Vector3(-.24,5.,0),1.1,EDGE)
	m.pipe(Vector3(-.24,5.,0),Vector3(-.15,5.,0),.75,HOT)


func _aegis(m) -> void:
	m.pipe(Vector3.UP,Vector3.UP*2.,5.9,BRASS)
	m.oval(Vector3(0,2,0),Vector3(5.4,5.2,5.4),ICE)
	for i in 12:
		var a := TAU*i/12.
		var v := Vector3(cos(a),0,sin(a))
		var rot := Vector3(0,-a,.33)
		m.box(v*2.8+Vector3.UP*2.45,Vector3(.87,2.52,1.3),DARK,rot)
		m.box(v*3.23+Vector3.UP*2.59,Vector3(.33,2.16,1.16),WHITE if i%3 else BRASS,rot)
		m.box(v*3.51+Vector3.UP*2.31,Vector3(.22,.17,.95),ICE,rot)
	m.pipe(Vector3.UP*4.17,Vector3.UP*4.53,2.93,EDGE)
	m.pipe(Vector3.UP*4.53,Vector3.UP*4.65,1.96,DARK)
	m.pipe(Vector3.UP*4.65,Vector3.UP*4.72,1.34,ICE)

	# Three raised capacitor arcs leave gaps between the shield contacts.
	for i in 18:
		var a := TAU*i/18.
		var v := Vector3(cos(a),0,sin(a))
		var rot := Vector3(0,-a,0)
		var p := v*2.23+Vector3.UP*4.04
		m.box(p,Vector3(.84,.47,.68),DARK,rot)
		m.box(p+Vector3.UP*.26,Vector3(.57,.12,.42),BRASS,rot)
		if i%6 in [0,4]:
			m.pipe(p,p+Vector3.UP*1.07,.39,EDGE)
		if i%6<5:
			m.box(p+Vector3.UP*1.05,Vector3(.32,.41,.82),BRASS,rot)
			m.box(p+Vector3.UP*1.29,Vector3(.22,.12,.61),ICE,rot)
		m.box(v*1.38+Vector3.UP*4.67,Vector3(.54,.33,.28),WHITE if i%3 else DARK,rot)
	m.pipe(Vector3.UP*4.71,Vector3.UP*4.98,1.82,BRASS)
	m.oval(Vector3.UP*4.96,Vector3(1.48,1.23,1.48),"3abdf526")


func _drive(m) -> void:
	m.box(Vector3(0,2.14,0),Vector3(7.47,2.04,3.95),DARK)
	for s in [-1.,1.]:
		for x in [-1.88,1.88]:
			var p := Vector3(x,2.9,0)
			var out := Vector3(-.21,.13,s)
			m.pipe(p,p+out*2.77,3.,EDGE)
			m.pipe(p+out*1.89,p+out*2.22,3.21,BRASS)
			m.pipe(p+out*2.75,p+out*3.44,2.61,DARK)
			m.pipe(p+out*3.43,p+out*3.55,2.13,HOT)
			m.pipe(p+out*3.54,p+out*3.58,1.43,"fff69e28")
			for j in 8:
				var a := j*TAU/8.
				m.box(p+out*3.02+Vector3(cos(a),sin(a),0)*1.34,Vector3(.21,.54,1.1),EDGE,Vector3(0,0,a))

			# Plume throat, ceramic petals and a copper injector hub.
			var tip := p+out*3.6
			m.pipe(tip,tip+out*.09,1.67,DARK)
			m.pipe(tip+out*.09,tip+out*.12,1.27,HOT)
			m.pipe(tip+out*.12,tip+out*.24,.82,BRASS)
			m.pipe(tip+out*.24,tip+out*.26,.49,"ffdf9922")
			for i in 16:
				var a := TAU*i/16.
				var v := Vector3(cos(a),sin(a),0)
				m.box(tip+v*1.16,Vector3(.33,.39,.91),WHITE if i%4 else BRASS,Vector3(0,-.21*s,a))
				m.box(tip+v*.76+out*.11,Vector3(.33,.08,.18),EDGE,Vector3(0,0,a))
			for j in 3:
				var vent := Vector3(x+.57*(j-1),4.56,s*1.6)
				m.box(vent,Vector3(.44,.21,1.45),DARK)
				m.box(vent+Vector3.UP*.12,Vector3(.16,.06,1.15),HOT)


func _survey(m) -> void:
	m.box(Vector3(0,2.,0),Vector3(7.77,1.95,5.46),DARK)
	for x in [-2.7,2.7]:
		for i in 3:
			var p := Vector3(x,3.,i*1.85-1.85)
			m.pipe(p-Vector3.UP*1.55,p+Vector3.UP*.89,1.72,BRASS)
			m.pipe(p+Vector3.UP*.53,p+Vector3.UP*.67,1.84,DARK)
			m.pipe(p+Vector3.UP*.89,p+Vector3.UP*1.13,1.27,WHITE)
	m.pipe(Vector3.UP*2.9,Vector3.UP*5.,1.4,EDGE)
	m.oval(Vector3.UP*5.08,Vector3(4.31,3.39,4.31),WHITE)
	m.pipe(Vector3.UP*4.86,Vector3.UP*5.39,4.4,DARK)
	m.pipe(Vector3.UP*5.,Vector3.UP*5.22,4.47,ICE)

	# Optical survey head with twin tracking antennae and color-coded sample caps.
	var c := Vector3(0,5.46,0)
	for ring in [[1.05,1.71,2.6,DARK],[1.71,1.88,2.49,BRASS],[1.88,2.02,2.11,EDGE],[2.02,2.11,1.88,DARK],[2.11,2.16,1.45,ICE]]:
		m.pipe(c+Vector3.RIGHT*ring[0],c+Vector3.RIGHT*ring[1],ring[2],ring[3])
	m.oval(c+Vector3.RIGHT*2.17,Vector3(.49,1.16,1.16),"124173")
	for s in [-1.,1.]:
		var base := Vector3(-1.77,4.14,s*1.8)
		m.pipe(base-Vector3.UP,base+Vector3.UP*2.05,.29,BRASS)
		m.pipe(base+Vector3.UP*2.05,base+Vector3.UP*3.49,.13,EDGE)
		m.oval(base+Vector3.UP*3.5,Vector3.ONE*.29,HOT)
		for j in 3:
			var top := Vector3(2.7*s,4.14,1.85*(j-1))
			m.pipe(top,top+Vector3.UP*.11,1.05,DARK)
			m.pipe(top+Vector3.UP*.11,top+Vector3.UP*.16,.65,[ICE,HOT,"5effae25"][j])
			if j != 1:
				m.box(Vector3(2.74*s,2.11,2.82*(j-1)),Vector3(1.28,1.14,.18),EDGE)


func _tender(m) -> void:
	for z in [-2.35,2.35]:
		m.box(Vector3(0,2.72,z),Vector3(7.69,3.32,1.42),EDGE)
		for i in 6:
			var p := Vector3(i*1.22-3,2.77,z*1.32)
			m.box(p,Vector3(1.04,2.8,.29),DARK)
			m.box(p+Vector3.UP*.81,Vector3(.62,.27,.35),ICE)
		m.box(Vector3(0,4.39,z),Vector3(7.73,.36,1.61),BRASS)
	for x in [-2.66,2.66]:
		m.box(Vector3(x,4.87,0),Vector3(1.01,.7,6.32),WHITE)
		m.box(Vector3(x,4.52,0),Vector3(1.34,.46,1.99),DARK)
		m.box(Vector3(x,4.2,0),Vector3(.79,.2,1.22),HOT)
	for i in 4:
		m.box(Vector3(i*1.79-2.69,1.9,0),Vector3(1.65,1.58,2.92),"b54527")

	# A suspended service sled with launch rails and illuminated latch teeth.
	for s in [-1.,1.]:
		for i in 6:
			var p := Vector3(i*1.22-3,2.54,3.29*s)
			m.box(p,Vector3(.76,1.42,.17),EDGE)
			m.box(p,Vector3(.31,1.13,.24),DARK)
			m.box(p+Vector3.UP*.25,Vector3(.12,.41,.27),HOT if i%3==0 else ICE)
		m.pipe(Vector3(-3.72,4.8,2.79*s),Vector3(3.72,4.8,2.79*s),.19,EDGE)
		m.box(Vector3(0,5.28,s*1.16),Vector3(6.69,.29,.29),DARK)
		m.box(Vector3(0,5.46,s*1.16),Vector3(5.18,.08,.15),ICE)
		m.box(Vector3(-.4,5.92,s*1.6),Vector3(2.9,.36,1.91),WHITE,Vector3(0,-.38*s,0))
		m.pipe(Vector3(-2.4,5.97,s*.77),Vector3(.76,5.97,s*.77),.91,EDGE)
		m.pipe(Vector3(-2.53,5.97,s*.77),Vector3(-2.4,5.97,s*.77),.79,ICE)
	m.box(Vector3(0,5.93,0),Vector3(4.63,.95,1.45),BRASS)
	m.oval(Vector3(.62,6.4,0),Vector3(2.31,.94,1.19),"15354d")
	m.box(Vector3(2.33,5.9,0),Vector3(.19,.37,.98),ICE)
