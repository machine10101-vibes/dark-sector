extends RefCounted

# Local +X points forward. One draw surface per subsystem, in its own
# normalized hit volume. Vertex alpha marks the energized components.
const Parts := preload("res://surface/parts.gd")
const STEEL := "b9d2e5"
const RIM := "637995"
const CASE := "293d56"
const GOLD := "dc914a"
const LAMP := "ffffff33"


static func build(key: String) -> Mesh:
	var m := Parts.new(true)
	match key:
		"Core": _reactor(m)
		"Drive": _drive(m)
		"Sensors": _array(m)
	return m.draft.commit()


static func _reactor(m: Parts) -> void:
	for tier in [[-.74,.64,1.32,CASE],[-.62,.48,1.43,LAMP],[.53,.69,1.69,RIM],
			[.69,.76,1.48,GOLD],[.76,.81,1.28,CASE],[.81,.85,.98,LAMP],[.85,.9,.72,CASE]]:
		m.pipe(Vector3.UP*tier[0],Vector3.UP*tier[1],tier[2],tier[3])
	m.oval(Vector3.UP*.91,Vector3(.48,.26,.48),LAMP)
	for i in 12:
		var a := TAU*i/12.
		var radial := Vector3(cos(a),0,sin(a))
		m.box(radial*.785,Vector3(.22,1.24,.23),STEEL if i%3 else GOLD,Vector3(0,-a,0))
		m.box(radial*.9,Vector3(.03,.76,.105),CASE,Vector3(0,-a,0))
		m.pipe(radial*.57+Vector3.UP*.77,radial*.57+Vector3.UP*.84,.078,STEEL)
	# Segmented containment collar, radial contacts and six external coolant loops.
	for i in 24:
		var a := TAU*i/24.
		var r := Vector3(cos(a),0,sin(a))
		var turn := Vector3(0,-a,0)
		m.box(r*.80+Vector3.UP*.73,Vector3(.30,.11,.18),CASE if i%2 else STEEL,turn)
		m.box(r*.81+Vector3.UP*.79,Vector3(.17,.024,.052),LAMP if i%3 else GOLD,turn)
		m.box(r*.94-Vector3.UP*.49,Vector3(.12,.19,.21),RIM,turn)
		if i%4==0:
			var elbow := r*1.05+Vector3.UP*.47
			m.pipe(r*.83+Vector3.UP*.67,elbow,.102,GOLD)
			m.pipe(elbow,r*1.05-Vector3.UP*.48,.094,GOLD)
			m.pipe(r*1.05-Vector3.UP*.48,r*.79-Vector3.UP*.60,.096,STEEL)
			m.pipe(elbow,elbow-Vector3.UP*.14,.15,CASE)
	for i in 16:
		var a := TAU*i/16.
		m.box(Vector3(cos(a)*.39,.91,sin(a)*.39),Vector3(.21,.08,.07),GOLD,Vector3(0,-a,0))


static func _drive(m: Parts) -> void:
	m.box(Vector3(.48,0,0),Vector3(.72,.9,1.64),RIM)
	for side in [-1,1]:
		var p := Vector3(0,0,side*.54)
		for tier in [[-.76,.52,.88,CASE],[-.85,-.65,1.,STEEL],[-.92,-.85,.88,GOLD],
				[-.94,-.92,.75,CASE],[-.96,-.94,.61,LAMP],[-.98,-.96,.38,CASE]]:
			m.pipe(p+Vector3.RIGHT*tier[0],p+Vector3.RIGHT*tier[1],tier[2],tier[3])
		for i in 6:
			var q := p+Vector3.RIGHT*(i*.17-.55)
			m.pipe(q,q+Vector3.RIGHT*.09,.98,LAMP if i%2 else RIM)
		for i in 6:
			var a := TAU*i/6.
			m.box(p+Vector3(0,cos(a),sin(a))*.493,Vector3(1.26,.09,.125),STEEL,Vector3(a,0,0))
		# Individual nozzle petals, recessed injector vanes and split cooling rails.
		for i in 18:
			var a := TAU*i/18.
			var ray := Vector3(0,cos(a),sin(a))
			m.box(p+ray*.455+Vector3.LEFT*.87,Vector3(.43,.10,.134),RIM if i%3 else GOLD,Vector3(a,0,-.11))
			m.box(p+ray*.36+Vector3.LEFT*1.04,Vector3(.14,.048,.103),CASE,Vector3(a,0,0))
			m.box(p+ray*.208+Vector3.LEFT*.99,Vector3(.048,.19,.026),STEEL,Vector3(a,0,0))
		m.pipe(p+Vector3.LEFT*1.01,p+Vector3.LEFT*1.045,.20,LAMP)
		for j in [-1,1]:
			var feed := p+Vector3(.61,.51,j*.2)
			m.pipe(feed,feed+Vector3.LEFT*1.17,.074,GOLD)
			m.pipe(feed+Vector3.LEFT*1.17,feed+Vector3(-.63,-.2,0),.075,CASE)


static func _array(m: Parts) -> void:
	m.box(Vector3(-.18,-.18,0),Vector3(1.1,.55,1.54),RIM)
	m.pipe(Vector3.DOWN*.55,Vector3.UP*.43,.95,CASE)
	m.pipe(Vector3.UP*.32,Vector3.UP*.46,1.05,GOLD)
	m.oval(Vector3.UP*.45,Vector3(.91,.74,.91),LAMP)
	for side in [-1,1]:
		var p := Vector3(0,.05,side*.77)
		m.box(p,Vector3(1.18,.62,.39),STEEL)
		for i in 5:
			m.box(p+Vector3(.18*i-.39,.32,0),Vector3(.11,.068,.35),CASE)
		for dy in [-.12,.12]:
			var tip := p+Vector3(.55,dy,0)
			m.pipe(tip,tip+Vector3.RIGHT*.48,.145,GOLD)
			m.pipe(tip+Vector3.RIGHT*.48,tip+Vector3.RIGHT*.62,.115,LAMP)
	for i in 5:
		var a := (i-2)*.34
		var p := Vector3(-cos(a),0,sin(a))*.69
		m.box(p+Vector3.UP*.59,Vector3(.13,.8,.21),RIM,Vector3(0,a,.18))
		m.box(p+Vector3.UP*.99+Vector3.LEFT*.07,Vector3(.14,.065,.22),LAMP,Vector3(0,a,.18))

	# Gimballed forward imager and the twin phase-array wings.
	for tier in [[.09,.57,.69,CASE],[.57,.65,.73,GOLD],[.65,.70,.63,STEEL],[.70,.74,.56,CASE],[.74,.75,.43,LAMP]]:
		var mount := Vector3.UP*.08
		m.pipe(mount+Vector3.RIGHT*tier[0],mount+Vector3.RIGHT*tier[1],tier[2],tier[3])
	m.oval(Vector3(.76,.08,0),Vector3(.21,.33,.33),"153d64")
	for side in [-1.,1.]:
		m.pipe(Vector3(-.25,.09,.88*side),Vector3(-.19,.36,1.18*side),.11,GOLD)
		var wing := Vector3(-.17,.34,side*1.22)
		m.box(wing,Vector3(1.08,.13,.46),RIM)
		for i in 6:
			for j in 2:
				var cell := wing+Vector3(i*.17-.425,.082,j*.20-.10)
				m.box(cell,Vector3(.15,.043,.18),CASE)
				m.box(cell+Vector3.UP*.03,Vector3(.095,.012,.11),LAMP if (i+j)%3 else GOLD)
		m.pipe(wing+Vector3(.36,.02,0),wing+Vector3(.48,.52,0),.041,GOLD)
		m.oval(wing+Vector3(.48,.52,0),Vector3.ONE*.079,LAMP)
