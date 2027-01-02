extends RefCounted

## Detail in the GLB's local frame. One shared mesh per type, including the
## left and right assemblies, so an entire squad can reuse the same surfaces.
const Parts := preload("res://surface/parts.gd")
const TYPES := ["fighter","picket","maul","mender","survey_probe","harvest_drone","salvage_tender","away_shuttle","pathfinder","prospector"]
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
				"harvest_drone": _grapple(m,side)
				"salvage_tender": _winch(m,side)
				"away_shuttle": _airlock(m,side)
				"pathfinder": _array(m,side)
				"prospector": _extractor(m,side)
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


	# Swept wingtip rails with a shielded outboard navigation strip.
	var rail := Vector3(-2.8,.57,side*7.34)
	var rake := Vector3(0,side*.34,0)
	m.box(rail,Vector3(7.4,.48,1.49),GRAPHITE,rake)
	m.box(rail+Vector3.UP*.33,Vector3(6.9,.33,1.28),RED,rake)
	m.box(rail+Vector3(-.6,.54,.21*side),Vector3(4.95,.12,.86),SHELL,rake)
	m.box(rail+Vector3(-.52,.43,.95*side),Vector3(5.33,.16,.19),ARC,rake)
	for i in 5:
		m.box(rail+Vector3(-2.4+i*.45,.65,(.84-.16*i)*side),Vector3(.21,.12,.77),GRAPHITE,rake)
	var tip := Vector3(-5.95,.72,side*8.56)
	m.pipe(tip-Vector3.RIGHT*.78,tip+Vector3.RIGHT*1.24,.78,TITANIUM)
	m.pipe(tip-Vector3.RIGHT*.91,tip-Vector3.RIGHT*.76,.63,FIRE)
	m.box(p+Vector3(.35,.09,1.45*side),Vector3(3.32,.47,1.98),TITANIUM,Vector3(0,side*.25,0))
	for j in 4:
		m.box(p+Vector3(j*.54-.7,.39,(1.46-j*.13)*side),Vector3(.26,.17,1.23),ARC if j==3 else GRAPHITE,Vector3(0,side*.25,0))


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


	# Protected tracking optics on the turret and an outboard louver array.
	var lens := p+Vector3(0,1.97,0)
	m.pipe(lens-Vector3.UP*.37,lens+Vector3.UP*.11,1.32,GRAPHITE)
	m.pipe(lens+Vector3.UP*.09,lens+Vector3.UP*.24,1.07,BRASS)
	m.oval(lens+Vector3.UP*.23,Vector3(.88,.77,.88),ARC)
	for j in 5:
		var tab := Vector3(j*.63-2.1,.78,(5.46+.22*j)*side)
		m.box(tab,Vector3(.57,1.83,1.92),GRAPHITE,Vector3(side*.52,0,-.24))
		m.box(tab+Vector3(.2,.75,.44*side),Vector3(.57,.29,1.98),BRASS,Vector3(side*.52,0,-.24))
		m.box(tab+Vector3(.2,.36,1.19*side),Vector3(.44,.18,.12),ARC)
	m.pipe(Vector3(-2.6,.54,5.1*side),Vector3(.68,.54,6.26*side),.53,TITANIUM)
	m.box(Vector3(-1.8,.32,side*4.65),Vector3(1.95,.43,2.4),TITANIUM)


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


	# Paired banks of recessed launch cells and reinforced torpedo saddles.
	var rack := Vector3(-2.3,2.74,1.82*side)
	m.box(rack,Vector3(6.,1.55,2.41),GRAPHITE)
	m.box(rack+Vector3.UP*.79,Vector3(6.17,.24,2.57),RED)
	for j in 3:
		var cell := rack+Vector3(j*1.95-1.95,.87,0)
		m.pipe(cell,cell+Vector3.UP*.29,1.79,TITANIUM)
		m.pipe(cell+Vector3.UP*.27,cell+Vector3.UP*.4,1.48,GRAPHITE)
		m.oval(cell+Vector3.UP*.36,Vector3(1.06,1.36,1.06),RED)
		m.pipe(cell+Vector3.UP*.92,cell+Vector3.UP*1.04,.52,FIRE)
		m.box(cell+Vector3(0,-.44,1.23*side),Vector3(1.62,.28,.16),BRASS)
	for x in [-2.55,1.27]:
		m.box(p+Vector3(x,.18,-1.49*side),Vector3(1.04,.78,2.15),TITANIUM)
		m.box(p+Vector3(x,.99,0),Vector3(.91,.36,1.83),BRASS)
		m.box(p+Vector3(x,1.21,0),Vector3(.55,.13,1.57),GRAPHITE)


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


	# Hydraulic wrists and a split welding head around the original beam.
	var elbow := p+Vector3(4.7,1.7,0)
	var tool := p+Vector3(7,.47,0)
	var axis := Vector3(0,0,side)
	m.pipe(elbow-axis*.58,elbow+axis*.58,1.12,GRAPHITE)
	m.pipe(elbow+axis*.57,elbow+axis*.71,.78,BRASS)
	m.pipe(elbow+axis*.7,elbow+axis*.77,.47,GREEN)
	m.pipe(elbow,tool,.61,SHELL)
	m.pipe(elbow+Vector3.UP*.42,tool+Vector3.UP*.38,.2,BRASS)
	m.pipe(tool-Vector3.RIGHT*.51,tool+Vector3.RIGHT*.44,1.14,GRAPHITE)
	m.pipe(tool+Vector3.RIGHT*.42,tool+Vector3.RIGHT*.59,.86,GREEN)
	for k in [-1.,1.]:
		var joint := tool+Vector3(1.26,.78*k,0)
		var end := joint+Vector3(1.22,-.36*k,0)
		m.pipe(tool,joint,.36,BRASS)
		m.pipe(joint,end,.31,TITANIUM)
		m.pipe(end,end+Vector3.RIGHT*.33,.22,GREEN)
	for j in 3:
		var a := p+Vector3(j*1.64-1.63,.97,side*.83)
		m.pipe(a-Vector3.UP*.7,a+Vector3.UP*.8,.21,BRASS)
		m.pipe(a+Vector3.UP*.78,a+Vector3(.05,.82,-side*.54),.19,BRASS)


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


	# Two articulated photovoltaic wings, with independent cell strings.
	var hinge := Vector3(-1.39,.37,side*5.49)
	m.pipe(hinge-Vector3.RIGHT*1.44,hinge+Vector3.RIGHT*1.44,.64,TITANIUM)
	m.pipe(hinge,hinge+Vector3(0,.77,2.24*side),.52,BRASS)
	var wing := hinge+Vector3(0,.78,3.28*side)
	m.box(wing,Vector3(5.74,.24,4.88),BRASS)
	for x in 4:
		for z in 4:
			var tile := wing+Vector3((x-1.5)*1.38,.16,(z-1.5)*1.17)
			m.box(tile,Vector3(1.31,.13,1.09),"113376" if (x+z)%2 else "194b95")
			m.box(tile+Vector3.UP*.074,Vector3(1.24,.023,.043),"549bdf")
	m.box(wing+Vector3(0,.18,2.44*side),Vector3(5.8,.17,.16),ARC)
	if side>0:
		m.pipe(c+n*.47,c+n*2.01,.19,BRASS)
		m.pipe(c+n*1.88,c+n*2.31,.46,ARC)
	for j in [-1.,1.]:
		m.pipe(c+Vector3(-n.y*j,n.x*j,side)*1.64,c+n*1.94,.096,TITANIUM)


static func _grapple(m, s: float) -> void:
	var root := Vector3(-2.,1.39,3.32*s)
	m.box(root,Vector3(5.2,1.05,1.13),GRAPHITE)
	for j in 5:
		m.box(root+Vector3(j*.89-1.82,.6,0),Vector3(.52,.33,1.22),BRASS,Vector3(0,0,.26))
	var elbow := Vector3(2.75,2.47,4.32*s)
	var wrist := Vector3(6.86,1.41,3.8*s)
	m.pipe(root,elbow,.84,RED)
	m.pipe(root+Vector3.UP*.55,elbow+Vector3.UP*.52,.3,SHELL)
	m.pipe(elbow,wrist,.66,TITANIUM)
	m.pipe(elbow,elbow.lerp(wrist,.55),.93,BRASS)
	for p in [elbow,wrist]:
		var axis := Vector3(0,0,s)
		m.pipe(p-axis*.74,p+axis*.77,1.51,GRAPHITE)
		m.pipe(p+axis*.77,p+axis*.84,1.16,BRASS)
		m.pipe(p+axis*.84,p+axis*.91,.69,GREEN)
	m.box(wrist+Vector3(.99,-.34,0),Vector3(2.52,.56,.86),GRAPHITE,Vector3(0,0,-.42))
	for i in 3:
		m.box(wrist+Vector3(1.3+.31*i,-.82-.13*i,0),Vector3(.21,.57,.69),SHELL,Vector3(0,0,-.42))


static func _winch(m, s: float) -> void:
	var hub := Vector3(-.96,2.66,s*4.45)
	var axis := Vector3(0,0,s)
	m.box(hub-Vector3.UP,Vector3(4.3,.85,2.68),RED)
	m.pipe(hub-axis*1.3,hub+axis*1.3,1.94,GRAPHITE)
	for j in 9:
		var c := hub+axis*(j*.24-1.)
		m.pipe(c,c+axis*.15,2.13,TITANIUM)
	for z in [-1.27,1.27]:
		var c: Vector3 = hub+axis*z
		m.pipe(c-axis*.13,c+axis*.13,2.76,BRASS)
		m.pipe(c+axis*.13,c+axis*.21,2.1,GRAPHITE)
		m.pipe(c+axis*.21,c+axis*.3,.83,FIRE)
		for i in 8:
			var bolt := c+Vector3(cos(TAU*i/8),sin(TAU*i/8),0)*.8
			m.pipe(bolt+axis*.2,bolt+axis*.27,.23,SHELL)
	var boom := Vector3(5.4,3.74,4.31*s)
	m.pipe(hub+Vector3.UP,boom,.18,SHELL)
	m.pipe(boom,boom-Vector3.UP*2.39,.51,GRAPHITE)
	m.box(boom,Vector3(1.26,.74,1.55),BRASS)
	m.box(boom+Vector3.UP*.45,Vector3(.73,.21,.96),ARC)


static func _airlock(m, s: float) -> void:
	var p := Vector3(-1.,1.41,s*3.29)
	m.box(p,Vector3(6.39,1.52,1.62),GRAPHITE)
	for j in 3:
		var c := p+Vector3(1.99*j-2.,0,0)
		m.box(c,Vector3(1.84,1.32,1.89),SHELL)
		m.box(c+Vector3(0,.02,s*.97),Vector3(1.57,1.11,.15),RED)
		m.box(c+Vector3(0,.04,s*1.07),Vector3(1.17,.49,.09),GRAPHITE)
		m.box(c+Vector3(0,.04,s*1.13),Vector3(.93,.22,.06),ARC)
		m.box(c+Vector3(0,.71,0),Vector3(.42,.17,1.8),RED)
	var hatch := Vector3(-3.12,2.08,0)
	if s>0.:
		m.pipe(hatch,hatch+Vector3.UP*.73,3.29,GRAPHITE)
		m.pipe(hatch+Vector3.UP*.72,hatch+Vector3.UP*.85,2.88,BRASS)
		m.pipe(hatch+Vector3.UP*.85,hatch+Vector3.UP*.93,2.41,TITANIUM)
		for i in 2:
			m.box(hatch+Vector3.UP*.99,Vector3(1.83,.14,.55),SHELL,Vector3(0,i*PI*.5,0))


static func _array(m, s: float) -> void:
	var p := Vector3(-.28,1.48,3.31*s)
	m.pipe(p-Vector3.UP,p+Vector3.UP*1.35,1.02,GRAPHITE)
	m.pipe(p+Vector3.UP*1.35,p+Vector3.UP*1.74,1.37,BRASS)
	var center := p+Vector3(0,2.48,s*.66)
	var normal := Vector3(.39,.71,.58*s).normalized()
	var across := normal.cross(Vector3.UP).normalized()
	var along := normal.cross(across)
	m.pipe(p+Vector3.UP,center,.52,TITANIUM)
	var tip := center+normal*2.35
	for i in 16:
		var a := TAU*i/16
		var dir := across*cos(a)+along*sin(a)
		var rim := center+dir*2.1+normal*.6
		m.pipe(center,rim,.32,BRASS if i%4==0 else TITANIUM)
		m.pipe(rim,center+(across*cos(a+TAU/16)+along*sin(a+TAU/16))*2.1+normal*.6,.18,ARC)
		if i%4==0:
			m.pipe(rim,tip,.11,SHELL)
	m.pipe(center,tip,.32,GRAPHITE)
	m.oval(tip,Vector3.ONE*.65,ARC)


static func _extractor(m, s: float) -> void:
	var p := Vector3(-1.2,1.56,s*2.72)
	m.box(p,Vector3(5.5,1.33,1.54),GRAPHITE)
	m.pipe(p-Vector3.RIGHT*2.3+Vector3.UP*.72,p+Vector3.RIGHT*3.1+Vector3.UP*.72,1.41,TITANIUM)
	for i in 7:
		var c := p+Vector3(i*.65-1.95,.72,0)
		m.pipe(c,c+Vector3.RIGHT*.39,1.65,BRASS if i%2 else RED)
	var bearing := Vector3(3.29,1.59,s*3.21)
	m.pipe(p+Vector3.RIGHT*2.,bearing,1.18,GRAPHITE)
	m.pipe(bearing-Vector3(0,0,.54),bearing+Vector3(0,0,.54),3.29,GRAPHITE)
	var face := bearing+Vector3(0,0,.57*s)
	m.pipe(face,face+Vector3(0,0,.07*s),2.83,BRASS)
	m.pipe(face+Vector3(0,0,.07*s),face+Vector3(0,0,.23*s),1.84,TITANIUM)
	m.pipe(face+Vector3(0,0,.23*s),face+Vector3(0,0,.28*s),.93,FIRE)
	for j in 12:
		var a := TAU*j/12
		m.box(bearing+Vector3(cos(a),sin(a),0)*1.74,Vector3(.71,.53,1.06),SHELL,Vector3(0,0,a+.42))
