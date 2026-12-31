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
