extends RefCounted
## Metres in hull-local coordinates. +X is the bow. Keep clear of the central
## turret, foredeck module shoes and the exhaust plane.
const Parts := preload("res://surface/parts.gd")
const INK := "122033"
const STEEL := "526173"
const EDGE := "bccad4"
const BRASS := "d78836"
const COOL := "57dcff19"
const HOT := "ff4c1911"
const RED := "9e3527"
const HULLS := ["vesper","anvil","kestrel","reaver","brood"]


static func build(hull: String) -> ArrayMesh:
	var m := Parts.new()
	for side in [-1.,1.]:
		match hull:
			"vesper": _radiator(m,side)
			"anvil": _freight(m,side)
			"kestrel": _launcher(m,side)
			"brood": _drones(m,side)
			"reaver": _lance(m,side)
	return m.draft.commit()


static func _launcher(m, side: float) -> void:
	var p := Vector3(-6,4.85,side*9.25)
	m.box(p,Vector3(17,1.25,7.5),INK)
	for end in [-1.,1.]:
		m.box(p+Vector3(0,.85,end*3.51),Vector3(16.8,1.4,.55),STEEL)
		m.box(p+Vector3(0,1.56,end*3.51),Vector3(15,.09,.28),COOL)
	for row in 2:
		for i in 4:
			var foot := p+Vector3(-5.55+3.7*i,0,(row-.5)*3.15)
			m.pipe(foot,foot+Vector3.UP*1.14,3.06,EDGE)
			m.pipe(foot+Vector3.UP*1.13,foot+Vector3.UP*1.32,2.69,INK)
			m.pipe(foot+Vector3.UP*1.31,foot+Vector3.UP*1.4,2.19,BRASS)
			m.pipe(foot+Vector3.UP*1.39,foot+Vector3.UP*1.54,1.77,STEEL)
			m.box(foot+Vector3(0,1.56,0),Vector3(1.32,.07,.22),COOL)
	for x in [-7.9,7.9]:
		m.box(p+Vector3(x,.92,0),Vector3(.91,1.29,6.52),EDGE)
		for j in 4:
			m.box(p+Vector3(x,1.6,j*1.51-2.3),Vector3(.94,.09,.55),BRASS,Vector3(0,.32,0))


static func _radiator(m, side: float) -> void:
	var p := Vector3(-12.,1.72,side*6.8)
	m.box(p,Vector3(35,2.35,4.45),INK)
	m.box(p+Vector3(0,.69,0),Vector3(33,1.4,3.31),COOL)
	for i in 15:
		var x := -15.4+2.2*i
		var h := 2.2+sin(i*PI/14.)*2.
		var tilt := Vector3(.32*side,0,.35)
		m.box(p+Vector3(x,h*.46,0),Vector3(1.32,h,3.87),STEEL,tilt)
		m.box(p+Vector3(x-.21,h*.68,side*.26),Vector3(1.02,h*.68,3.99),EDGE,tilt)
		m.box(p+Vector3(x-.61,h-.05,side*.59),Vector3(.32,.21,3.99),COOL,tilt)
	for i in 2:
		var foot := p+Vector3(-17.5,.16+i*.89,side*2.27)
		m.pipe(foot,foot+Vector3.RIGHT*34,.49,BRASS if i==0 else STEEL)
		for j in 5:
			var q := foot+Vector3.RIGHT*(1+j*7.88)
			m.pipe(q,q+Vector3.RIGHT*.71,.76,INK)


static func _freight(m, side: float) -> void:
	for i in 3:
		var p := Vector3(-16.+i*12.,8.,side*11.6)
		m.box(p,Vector3(9.7,1.83,11.1),INK)
		for end in [-1.,1.]:
			var rail := p+Vector3(4.06*end,1.12,0)
			m.box(rail,Vector3(1.14,1.18,11.43),BRASS)
			for j in 5:
				m.box(rail+Vector3(0,.64,j*2.15-4.3),Vector3(1.24,.13,.96),INK,Vector3(0,.42,0))
		m.box(p+Vector3(0,1.22,0),Vector3(6.4,1.2,9.56),STEEL)
		for j in 5:
			m.box(p+Vector3(0,1.96,j*1.8-3.6),Vector3(5.6,.4,1.08),EDGE)
		for end in [-1.,1.]:
			var toe := p+Vector3(3.96*end,-.03,side*5.53)
			m.box(toe,Vector3(1.6,3.21,1.01),STEEL)
			m.box(toe+Vector3(0,.88,side*.52),Vector3(1.17,.43,.08),"ffe57b00")


static func _drones(m, side: float) -> void:
	for i in 4:
		var p := Vector3(-32+i*12.8,6.24,side*23.7)
		m.box(p,Vector3(11.78,2.4,12.1),INK)
		for j in 5:
			var at := p+Vector3(-4+j*2,1.56,0)
			m.box(at,Vector3(1.74,.93,10.57),RED)
			m.box(at+Vector3(0,.53,0),Vector3(.78,.2,8.43),STEEL)
		for end in [-1.,1.]:
			m.box(p+Vector3(5.14*end,1.53,0),Vector3(.66,2.2,12),EDGE)
			m.box(p+Vector3(5.14*end,2.66,0),Vector3(.48,.16,10.),HOT)
		var mouth := p+Vector3(0,-.89,side*6.52)
		m.box(mouth,Vector3(11.98,5.51,2.7),STEEL)
		m.box(mouth+Vector3(0,0,side*1.38),Vector3(10.97,4.46,.19),INK)
		for j in 3:
			m.box(mouth+Vector3(0,j-1.,side*1.53),Vector3(9.84,.38,.17),HOT)
		m.box(mouth+Vector3(0,-2.28,side*3.1),Vector3(11.76,.48,5.),STEEL)
		for end in [-1.,1.]:
			m.box(mouth+Vector3(end*4.71,-2.,side*3.1),Vector3(.42,.14,4.97),"ffcb4c00")


static func _lance(m, side: float) -> void:
	var p := Vector3(5,5.2,side*9.5)
	m.box(p-Vector3.UP*1.4,Vector3(28,2.7,5.22),INK)
	m.pipe(p+Vector3.LEFT*13,p+Vector3.RIGHT*29,2.91,STEEL)
	for i in 10:
		var q := p+Vector3.RIGHT*(i*2.54-11)
		m.pipe(q,q+Vector3.RIGHT*2.,4.12 if i<5 else 3.54,RED if i%3 else EDGE)
		m.pipe(q+Vector3.RIGHT*2.,q+Vector3.RIGHT*2.47,3.02,HOT)
	for j in [-1.,1.]:
		var rail := p+Vector3(20,j*1.35,0)
		m.box(rail,Vector3(26,1.36,2.9),STEEL)
		m.box(rail+Vector3(0,j*.7,0),Vector3(24,.23,.86),"ff9b3322")
		m.box(rail+Vector3(11,0,0),Vector3(5,1.67,3.3),RED)
	m.pipe(p+Vector3.RIGHT*28,p+Vector3.RIGHT*29.17,1.98,HOT)
