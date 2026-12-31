extends RefCounted

## Detail in the GLB's local frame. One shared mesh per type, including the
## left and right assemblies, so an entire squad can reuse the same surfaces.
const Parts := preload("res://surface/parts.gd")
const TYPES := ["fighter","picket","maul","mender","survey_probe"]
const GRAPHITE := "172435"
const TITANIUM := "718297"
const SHELL := "dbe2da"
const BRASS := "ba702b"
const ARC := "44d4ff36"
const GREEN := "43ffac22"
const RED := "c34421"
const FIRE := "ff6e2239"
var models := {}


func fit(ship: MeshInstance3D, hull: String) -> void:
	if hull not in TYPES:
		return
	if not models.has(hull):
		var m := Parts.new(true)
		for side in [-1.,1.]:
			match hull:
				"fighter": _cannon(m,side)
				"picket": _defense(m,side)
				"maul": _torpedo(m,side)
				"mender": _welder(m,side)
				"survey_probe": _scanner(m,side)
		models[hull] = m.draft.commit()
	var hardware := MeshInstance3D.new()
	hardware.mesh = models[hull]
	hardware.name = "WingDetail"
	ship.add_child(hardware)


static func _cannon(m, side: float) -> void:
	var p := Vector3(-1.5,.87,side*4.14)
	m.box(p,Vector3(5.65,.91,1.48),GRAPHITE)
	m.box(p+Vector3.UP*.43,Vector3(4.8,.34,1.31),RED)
	for j in 7:
		m.box(p+Vector3(-2.02+.45*j,.65,0),Vector3(.23,.15,1.12),TITANIUM,Vector3(0,0,.22))
	for z in [-.33,.33]:
		var a := p+Vector3(1.45,.25,z)
		m.pipe(a,a+Vector3.RIGHT*5.35,.47,TITANIUM)
		for i in 5:
			var b := a+Vector3.RIGHT*(1.55+i*.45)
			m.pipe(b,b+Vector3.RIGHT*.25,.59,GRAPHITE)
		m.pipe(a+Vector3.RIGHT*4.57,a+Vector3.RIGHT*5.26,.6,BRASS)
		m.pipe(a+Vector3.RIGHT*5.33,a+Vector3.RIGHT*5.39,.36,ARC)
	m.box(p+Vector3(0,.06,side*.77),Vector3(3.87,.17,.08),ARC)
	m.box(Vector3(-4.7,1.,6.1*side),Vector3(2.8,2.1,.27),RED,Vector3(.32*side,0,-.47))
	m.box(Vector3(-5.16,1.89,6.39*side),Vector3(2.49,.2,.29),SHELL,Vector3(.32*side,0,-.47))


static func _defense(m, side: float) -> void:
	var p := Vector3(.56,1.25,side*3.55)
	m.pipe(p,p+Vector3.UP*.53,2.95,GRAPHITE)
	m.pipe(p+Vector3.UP*.53,p+Vector3.UP*.68,2.72,ARC)
	m.pipe(p+Vector3.UP*.68,p+Vector3.UP*.89,2.78,BRASS)
	m.box(p+Vector3.UP*1.18,Vector3(2.18,.87,2.12),TITANIUM)
	m.box(p+Vector3.UP*1.57,Vector3(1.7,.38,1.61),SHELL)
	m.box(p+Vector3(.79,1.64,0),Vector3(.28,.33,.93),GRAPHITE)
	m.box(p+Vector3(.95,1.66,0),Vector3(.08,.16,.67),ARC)
	for z in [-.62,.62]:
		var a := p+Vector3(.76,1.18,z)
		for i in 3:
			var b := a+Vector3(0,sin(i*TAU/3),cos(i*TAU/3))*.17
			m.pipe(b,b+Vector3.RIGHT*2.95,.187,GRAPHITE)
		for offset in [1.45,2.54]:
			var b: Vector3 = a+Vector3.RIGHT*offset
			m.pipe(b,b+Vector3.RIGHT*.23,.58,BRASS)
	for i in 6:
		m.box(p+Vector3(-.7+i*.25,1.18,side*1.09),Vector3(.12,.49,.1),GRAPHITE)


static func _torpedo(m, side: float) -> void:
	var p := Vector3(-.8,1.72,side*5.75)
	for x in [-3.,2.]:
		m.box(p+Vector3(x,-.88,0),Vector3(1.28,1.05,2.94),GRAPHITE)
		m.box(p+Vector3(x,-.59,0),Vector3(.61,1.35,3.),BRASS)
	m.pipe(p-Vector3.RIGHT*4.68,p+Vector3.RIGHT*3.67,1.92,SHELL)
	for x in [-4.61,-3.7,-1.7,1.85,3.4]:
		var a: Vector3 = p+Vector3.RIGHT*x
		m.pipe(a,a+Vector3.RIGHT*.31,2.02,GRAPHITE)
	m.pipe(p+Vector3.RIGHT*3.65,p+Vector3.RIGHT*4.14,1.9,BRASS)
	m.oval(p+Vector3.RIGHT*4.05,Vector3(3.3,1.91,1.91),RED)
	m.pipe(p+Vector3.RIGHT*5.54,p+Vector3.RIGHT*5.77,.64,FIRE)
	for i in 4:
		var a := i*PI*.5+PI*.25
		m.box(p+Vector3(-3.91,cos(a)*1.01,sin(a)*1.01),Vector3(2.2,.85,.16),RED,Vector3(a,0,-.24))
	m.box(p+Vector3(0,1.,0),Vector3(3.1,.13,.45),TITANIUM)
	for i in 4:
		m.box(p+Vector3(i*.54-.91,1.08,0),Vector3(.27,.08,.26),FIRE)


static func _welder(m, side: float) -> void:
	var p := Vector3(-1.,1.28,side*3.68)
	m.box(p,Vector3(5.5,.89,1.82),GRAPHITE)
	for i in 3:
		var a := p+Vector3(-1.63+i*1.64,0,0)
		m.pipe(a,a+Vector3.UP*.67,1.54,TITANIUM)
		m.pipe(a+Vector3.UP*.67,a+Vector3.UP*1.65,1.29,GREEN)
		for k in 4:
			var b := a+Vector3(sin(k*PI*.5),0,cos(k*PI*.5))*.64
			m.pipe(b,b+Vector3.UP*1.75,.18,GRAPHITE)
		m.pipe(a+Vector3.UP*1.65,a+Vector3.UP*1.87,1.47,SHELL)
		m.pipe(a+Vector3.UP*1.87,a+Vector3.UP*1.98,.91,GRAPHITE)
		m.box(a+Vector3.UP*2.,Vector3(.6,.06,.18),GREEN)
		m.box(a+Vector3.UP*2.,Vector3(.18,.06,.6),GREEN)
	m.pipe(p+Vector3(2,.87,0),p+Vector3(4.7,1.7,0),.3,BRASS)
	m.pipe(p+Vector3(4.7,1.7,0),p+Vector3(7,.47,0),.24,GREEN)


static func _scanner(m, side: float) -> void:
	var p := Vector3(-2.73,1.35,0)
	var n := Vector3(.67,.742,0)
	m.pipe(p,p+Vector3.UP*1.41,.74,TITANIUM)
	var c := p+Vector3.UP*1.83
	var start := 0 if side<0 else 12
	for i in range(start,start+12):
		var a := TAU*i/24.
		var ray := Vector3(-n.y*cos(a),n.x*cos(a),sin(a))
		var q := c+ray*2.32
		var next := a+TAU/24.
		var b := c+Vector3(-n.y*cos(next),n.x*cos(next),sin(next))*2.32
		m.pipe(q,b,.36,BRASS if i%3==0 else TITANIUM)
		m.pipe(q-n*.2,b-n*.2,.16,ARC)
		if i%4==0:
			m.pipe(c,q,.17,GRAPHITE)
	if side>0:
		m.pipe(c-n*.46,c+n*.46,1.54,GRAPHITE)
		m.pipe(c+n*.46,c+n*.59,1.25,ARC)
		m.oval(c+n*.56,Vector3.ONE*.76,SHELL)
	m.box(Vector3(-1.41,.28,side*5.48),Vector3(5.,.31,.25),BRASS)
	for x in [-3.47,.65]:
		m.oval(Vector3(x,.51,side*5.48),Vector3.ONE*.42,ARC)
