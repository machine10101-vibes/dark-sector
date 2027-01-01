extends Node3D
## Twin lift pods, split service doors and a hinged loading ramp.
const Parts := preload("res://surface/parts.gd")
const PLATE := "a6b4bf"
const EDGE := "506175"
const STEEL := "293446"
const BLACK := "0a1421"
const TRIM := "f18a34"
const ICE := "60ecff00"
const FIRE := "ff983400"
var ramp: MeshInstance3D
var doors := []
var pods := []
var flames := []
var workshop := preload("res://surface/workshop.gd").new()
var lamp := OmniLight3D.new()


func _init() -> void:
	var m := Parts.new()
	m.box(Vector3(0,1.56,.59),Vector3(3.36,2.09,3.72),STEEL)
	m.box(Vector3(0,.54,0),Vector3(3.62,.26,4.55),BLACK)
	m.box(Vector3(0,2.78,.06),Vector3(3.45,.41,4.81),EDGE)
	m.box(Vector3(0,2.99,.52),Vector3(2.71,.23,3.28),PLATE)
	m.oval(Vector3(0,1.65,2.08),Vector3(3.5,2.27,2.89),EDGE)
	m.oval(Vector3(0,2.24,2.12),Vector3(3.08,1.3,2.62),"133854")
	m.box(Vector3(0,2.79,2.29),Vector3(.12,.13,2.26),PLATE,Vector3(.32,0,0))
	for j in 9:
		m.box(Vector3(0,3.114,-.89+j*.131),Vector3(1.3,.04,.071),STEEL)
	# Recessed fabrication bench and illuminated instrument displays.
	m.box(Vector3(0,1.54,-1.32),Vector3(2.59,1.98,.2),BLACK)
	m.box(Vector3(0,1.48,-1.66),Vector3(2.38,.13,.76),EDGE)
	m.box(Vector3(0,2.16,-1.48),Vector3(1.14,.53,.1),"102e42")
	for i in 6:
		m.box(Vector3(.17*sin(i),2.32-i*.062,-1.539),Vector3(.47+.2*cos(i),.021,.018),ICE)
	for side in [-1.,1.]:
		var s: float = side
		m.box(Vector3(1.46*s,1.66,-1.81),Vector3(.54,2.26,1.03),PLATE)
		m.box(Vector3(1.48*s,1.62,-2.34),Vector3(.34,1.73,.07),STEEL)
		m.box(Vector3(1.47*s,2.09,-2.39),Vector3(.073,.59,.05),ICE)
		m.box(Vector3(1.47*s,1.,-2.39),Vector3(.22,.13,.05),FIRE)
		m.box(Vector3(1.54*s,2.81,0),Vector3(.4,.38,4.69),PLATE,Vector3(0,0,-.55*s))
		m.box(Vector3(1.18*s,3.106,.55),Vector3(.17,.025,3.08),TRIM)
		m.box(Vector3(.81*s,2.82,-2.366),Vector3(1.36,.135,.075),ICE)
		for i in 4:
			m.box(Vector3(.8*s,1.03,-1.61-i*.114),Vector3(.59,.65,.1),EDGE)
			m.box(Vector3(.81*s,.86+i*.145,-2.032),Vector3(.38,.057,.026),BLACK)
			m.box(Vector3(.86*s,1.75+i*.15,-1.49),Vector3(.4,.077,.14),FIRE if i==2 else EDGE)
		for z in [-1.63,1.59]:
			m.box(Vector3(1.79*s,1.83,z),Vector3(.61,.76,.66),STEEL)
			m.pipe(Vector3(1.5*s,1.26,z),Vector3(2.38*s,.15,z),.22,BLACK)
			m.pipe(Vector3(1.91*s,.78,z),Vector3(2.38*s,.15,z),.15,PLATE)
			m.box(Vector3(2.38*s,.086,z),Vector3(.78,.17,1.12),STEEL)
			m.box(Vector3(2.38*s,.162,z),Vector3(.65,.075,.77),TRIM)
		var panel := Parts.new()
		panel.box(Vector3.ZERO,Vector3(1.19,1.99,.115),EDGE)
		for j in 3:
			panel.box(Vector3(0,.644*j-.635,-.071),Vector3(1.115,.592,.078),PLATE)
		panel.box(Vector3(.31*s,0,-.116),Vector3(.185,1.95,.042),TRIM)
		panel.box(Vector3(-.531*s,0,-.122),Vector3(.052,1.97,.046),BLACK)
		for j in 5:
			panel.box(Vector3(.03*s,-.51+j*.116,-.126),Vector3(.25,.044,.02),BLACK)
			panel.box(Vector3(.07*s,.47+j*.075,-.126),Vector3(.24,.038,.02),FIRE if j==0 else STEEL)
		doors.append(panel.build(self))
		var pod := Parts.new()
		pod.box(Vector3.ZERO,Vector3(1.29,1.04,4.38),STEEL)
		for j in 6:
			var z := -1.86+j*.73
			pod.box(Vector3(0,.493,z),Vector3(1.27,.32,.681),TRIM if j in [1,4] else PLATE)
			pod.box(Vector3(.61*s,0,z),Vector3(.29,1.01,.675),TRIM if j in [1,4] else EDGE)
			for k in 3:
				pod.box(Vector3(.765*s,.11*k-.18,z),Vector3(.036,.061,.43),BLACK)
		pod.box(Vector3(.51*s,.69,1.38),Vector3(.12,.87,1.68),STEEL,Vector3(-.36,0,0))
		pod.box(Vector3(.51*s,1.094,1.21),Vector3(.135,.059,1.69),TRIM,Vector3(-.36,0,0))
		for j in 4:
			pod.pipe(Vector3(0,0,-2.05-.12*j),Vector3(0,0,-2.18-.12*j),1.2-j*.125,[EDGE,BLACK,STEEL,ICE][j])
		pod.pipe(Vector3(0,0,-2.52),Vector3(0,0,-2.56),.55,BLACK)
		pod.pipe(Vector3(0,0,-2.56),Vector3(0,0,-2.58),.39,ICE)
		var node := pod.build(self,Vector3(2.44*s,1.68,0))
		pods.append(node)
		var jets := Parts.new()
		for z in [-1.35,1.35]:
			pod = Parts.new()
			pod.pipe(Vector3(0,-.4,z),Vector3(0,-.79,z),1.12,BLACK)
			pod.pipe(Vector3(0,-.79,z),Vector3(0,-.82,z),.84,ICE)
			pod.build(node)
			jets.oval(Vector3(0,-.8,z),Vector3(.54,1.83,.54),ICE)
		jets.oval(Vector3(0,.8,-3.59),Vector3(.38,.4,2.32),ICE)
		flames.append(jets.build(node,Vector3(0,-.8,0)))
	m.build(self)
	var door := Parts.new()
	door.box(Vector3(0,0,-1.25),Vector3(2.33,.14,2.54),STEEL)
	for s in [-1,1]:
		door.box(Vector3(s*.59,-.084,-1.25),Vector3(1.04,.05,2.37),EDGE)
		door.box(Vector3(s*.98,-.118,-1.25),Vector3(.14,.04,2.33),TRIM)
		for k in 5:
			door.box(Vector3(s*.43,-.127,-.31-k*.15),Vector3(.57,.045,.076),BLACK)
		door.box(Vector3(s*.47,-.145,-1.82),Vector3(.54,.031,.056),ICE)
	for j in 15:
		door.box(Vector3(0,.07,-.093-j*.163),Vector3(2.19,.036,.12),EDGE)
	for s in [-1,1]:
		door.box(Vector3(s*1.069,.088,-1.24),Vector3(.088,.047,2.48),TRIM)
		for j in 5:
			door.box(Vector3(s*.947,.102,-.247-j*.49),Vector3(.066,.022,.204),ICE)
	# The guide strips and folding edge guards travel with the ramp.
	for s in [-1.,1.]:
		for j in 8:
			var z := -.17-.306*j
			door.box(Vector3(s*.71,.107,z),Vector3(.16,.027,.244),BLACK)
			door.box(Vector3(s*.71,.126,z),Vector3(.096,.014,.163),ICE if j%2==0 else TRIM)
			door.box(Vector3(s*.22,.108,z),Vector3(.446,.025,.068),TRIM if j%3==0 else PLATE,Vector3(0,-s*.47,0))
		for z in [-.21,-1.26,-2.35]:
			door.pipe(Vector3(s*1.04,.11,z),Vector3(s*1.04,.242,z),.084,BLACK)
		door.pipe(Vector3(s*1.04,.242,-.21),Vector3(s*1.04,.242,-2.35),.069,PLATE)
		door.box(Vector3(s*1.04,.24,-1.28),Vector3(.075,.075,.45),TRIM)
	ramp = door.build(self,Vector3(0,.65,-2.36))
	add_child(workshop)
	add_child(lamp)
	lamp.light_color = Color("83ddff")
	lamp.omni_range = 5.
	lamp.position = Vector3(0,2.24,-2.83)
	deploy(1.)


func deploy(t: float) -> void:
	workshop.deploy(t)
	var open := smoothstep(.52,.86,t)
	ramp.rotation.x = lerpf(PI*.5,-.238,open)
	lamp.light_energy = open*2.8
	for i in 2:
		var s := -1. if i==0 else 1.
		doors[i].position = Vector3(s*(.599+1.24*smoothstep(.54,.81,t)),1.65,-2.185)
		pods[i].position.x = s*(2.44+1.29*open)
		flames[i].visible = t<.525
		flames[i].scale.y = maxf(.02,1.-smoothstep(.35,.53,t))
