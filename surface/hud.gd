extends Control

const WHITE := Color("f0f6ff")
const CYAN := Color("76efff")
const GOLD := Color("ffc562")
const MINT := Color("75ffae")
const RED := Color("ff725c")
const INK := Color("090e20e6")
const DIM := Color("a4bcd2")
var trip
var drawn_screen := ""
var k := 1.
var w: float
var h: float
var zones := {}
var chart := Rect2()
var tall := false


func pick(p: Vector2) -> String:
	for key in zones:
		if zones[key].has_point(p/k):
			return key
	return ""


func _text(s: String, p: Vector2, px := 18, col := WHITE, center := true, title := false) -> void:
	var f := ThemeKit.DISPLAY if title else ThemeKit.CONSOLE
	if center:
		p.x -= f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	draw_string_outline(f,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color("040817dd"))
	draw_string(f,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)


func _button(id: String, label: String, r: Rect2, active := false) -> void:
	zones[id] = r
	draw_rect(r,Color("154560") if active else Color("10192c"))
	draw_rect(r,CYAN if active else Color("47617b"),false,1.5)
	if active:
		draw_rect(Rect2(r.position,Vector2(4,r.size.y)),CYAN)
	_text(label,r.get_center()+Vector2(0,7),22,WHITE if active else DIM)


func _draw() -> void:
	if trip == null or trip.body.is_empty() or size.x < 10:
		return
	zones.clear()
	drawn_screen = trip.screen
	tall = size.aspect() <= 1.24
	k = minf(size.x/568.,size.y/870.) if tall else size.y/720.
	w = size.x/k
	h = size.y/k
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*k)
	match trip.screen:
		"map": _map()
		"descent":
			draw_rect(Rect2(0,0,w,h),Color(WHITE,smoothstep(.88,1.,trip.descent)))
			_text("JUMPER    /    "+trip.body.name.to_upper(),Vector2(w*.5,h-121),18,CYAN,true,true)
			_text("%s KM    ·    DESCENDING" % snappedf(trip.altitude,.1),Vector2(w*.5,h-86),25)
			draw_rect(Rect2(w*.5-168,h-64,336,3),INK)
			draw_rect(Rect2(w*.5-168,h-64,336*trip.descent,3),GOLD)
			_button("skip","Skip",Rect2(w-112,22,90,47))
		"landing","ascent":
			var returning: bool = trip.screen=="ascent"
			var stage := "Landing" if trip.deployment < .52 else "Opening service bay"
			if returning:
				stage = "Liftoff" if trip.deployment<.52 else "Securing cargo"
			var progress: float = 1.-trip.deployment if returning else trip.deployment
			draw_rect(Rect2(w*.5-199,h-108,398,67),INK)
			_text(stage.to_upper(),Vector2(w*.5,h-66),21,CYAN,true,true)
			draw_rect(Rect2(w*.5-199,h-43,398*progress,3),GOLD)
			_button("skip","Skip",Rect2(w-112,22,90,47))
		"jumper": _jumper()
		"walk","pause","down":
			_walk()
			if trip.screen != "walk":
				zones.clear()
				_pause()


func _map() -> void:
	var width := 458. if not tall else minf(534.,w-34.)
	var x := w-width-50. if not tall else (w-width)*.5
	var y := (h-624.)*.5 if not tall else h-660.
	draw_rect(Rect2(x,y,width,624),INK)
	draw_rect(Rect2(x,y,width,2),CYAN)
	x += 24
	width -= 48
	var center := x+width*.5
	_text("PLANETFALL",Vector2(x,y+45),27,WHITE,false,true)
	_text("PRACTICE" if trip.practice else "CAMPAIGN",Vector2(x+width-46,y+43),17,GOLD)
	if trip.practice:
		var span := (width+6.)/float(Game.defs.system.planets.size())
		for i in Game.defs.system.planets.size():
			var item: Dictionary = Game.defs.system.planets[i]
			_button(item.id,item.name,Rect2(x+i*span,y+66,span-6.,48),trip.body.id == item.id)
	else:
		_text(trip.body.name.to_upper()+"    /    JUMPER",Vector2(x,y+99),24,CYAN,false,true)
	var selected: Dictionary = trip.atlas.at_pin(trip.pin)
	var place: String = trip.Sortie.SITES[trip.body.id] if trip.pin == Vector2.ZERO else "%.2f°   %.2f°" % [trip.pin.y,trip.pin.x]
	_text(place,Vector2(x,y+142),18,CYAN,false)
	_text("%d km radius" % trip.body.radius_km,Vector2(x+width-102,y+142),17,DIM,false)
	chart = Rect2(x,y+155,width,155)
	zones.pin = chart
	draw_texture_rect(trip.chart.texture,chart,false)
	draw_rect(chart,Color("0813242b"))
	for i in range(1,8):
		draw_line(chart.position+Vector2(width*i/8.,0),chart.position+Vector2(width*i/8.,155),Color(WHITE,.22))
	for i in range(1,4):
		draw_line(chart.position+Vector2(0,i*155./4.),chart.position+Vector2(width,i*155./4.),Color(WHITE,.22))
	var pin: Vector2 = chart.get_center()+trip.pin*chart.size/Vector2(360,-180)
	draw_circle(pin,11,INK)
	draw_circle(pin,9,WHITE,false,2,true)
	draw_circle(pin,3,GOLD)
	for i in 4:
		var zone: Dictionary = trip.Sortie.Atlas.WORLDS[trip.body.id][i]
		var active: bool = zone.id == selected.id
		var cell := Vector2(x+(i%2)*(width*.5+3.),y+319+58*(i/2))
		var box := Rect2(cell,Vector2(width*.5-3.,52))
		zones["biome_"+str(i)] = box
		draw_rect(box,Color("163e51") if active else Color("101e30"))
		draw_rect(box,CYAN if active else Color("31465f"),false,1.25)
		draw_rect(Rect2(cell+Vector2(6,7),Vector2(5,38)),Color(zone.color))
		_text(zone.label,cell+Vector2(18,21),18,WHITE,false)
		var key: String = trip.Sortie.Atlas.stock_key(trip.body.id,zone.id)
		var amount := "" if trip.practice else "  ×%d" % Game.sim.deposits.get(key,0)
		_text(zone.name+amount,cell+Vector2(18,42),17,GOLD if active else DIM,false)
	var warning: bool = trip.body.protected and not trip.practice
	var species: Dictionary = trip.Sortie.Fauna.SPECIES[trip.body.id]
	var extras: Array = trip.Sortie.Atlas.EXTRAS[trip.body.id]
	_text("Green marker   /   "+extras[0].name,Vector2(center,y+448),16,MINT)
	var hint: String = "Protected   /   Samples raise Compact heat" if warning else species.hunter+"   ·   "+extras[1].name
	_text(hint,Vector2(center,y+469),16,GOLD if warning else DIM)
	_button("land","Launch jumper",Rect2(x,y+480,width,57),true)
	_button("reset","Default pad",Rect2(x,y+547,width*.57,51))
	_button("exit","Back",Rect2(x+width*.57+9,y+547,width*.43-9,51))


func _pause() -> void:
	draw_rect(Rect2(0,0,w,h),Color("050916a0"))
	var x := w*.5
	var y := h*.5-237
	var down: bool = trip.screen == "down"
	draw_rect(Rect2(x-244,y,488,474),INK)
	draw_rect(Rect2(x-244,y,488,3),RED if down else CYAN)
	_text("SIGNAL LOST" if down else "FIELD LOG",Vector2(x,y+52),27,WHITE,true,true)
	_text("%s    /    %d m traveled    /    %d sites" % [trip.body.name,int(trip.run.traveled),trip.run.mapped.size()],Vector2(x,y+94),21,CYAN)
	var coords: Vector2 = trip.run.coordinates()
	_text("%.5f°     %.5f°     ·     %d samples" % [coords.y,coords.x,trip.run.samples],Vector2(x,y+127),21)
	var entries := PackedStringArray()
	for id in trip.run.pack:
		entries.append("%s ×%d" % [trip.Sortie.Atlas.find_resource(id).name,trip.run.pack[id]])
	if not trip.run.bay.locker.is_empty():
		entries.append("Stored ×%d" % [trip.run.samples-trip.run.bay.pack_size(trip.run)])
	if entries.is_empty():
		entries.append("Approach a deposit and select Gather")
	for i in ceili(entries.size()/2.):
		_text("    ·    ".join(entries.slice(i*2,i*2+2)),Vector2(x,y+154+i*22),18,MINT)
	y += 60.
	var info := "Practice only   /   Campaign unchanged" if trip.practice else "Return to orbit to keep survey data and samples"
	if down:
		info = "Rescue complete   /   Field pack lost"
	elif trip.body.protected and trip.run.samples > 0 and not trip.practice:
		info = "Protected samples will raise Compact heat"
	_text(info,Vector2(x,y+167),20,GOLD)
	_button("retry" if down else "resume","Redeploy" if down else "Resume",Rect2(x-211,y+193,422,55),true)
	if not down and not trip.practice:
		_button("return","Return to orbit",Rect2(x-211,y+260,422,55))
	else:
		_button("exit","Back to title" if trip.practice else "Back to ship",Rect2(x-211,y+260,422,55))
	if not down and not trip.practice:
		_button("exit","Abort and discard field pack",Rect2(x-211,y+326,422,54))
	else:
		_text("WASD   Move     /     Space   Fire     /     E   Survey",Vector2(x,y+355),19,DIM)


func _circle(p: Vector2, r: float, id: String, glyph: String, key: String, col: Color, wait := 0.) -> void:
	zones[id] = Rect2(p-Vector2.ONE*(r+6),Vector2.ONE*(r+6)*2)
	draw_circle(p,r,INK)
	draw_circle(p,r,col if wait<=0 else DIM,false,2.,true)
	draw_arc(p,r-5,-PI/2.,4.63,40,Color(col,.38),1.5,true)
	if wait > 0:
		_text("%.1f" % wait,p+Vector2(0,7),22,DIM)
	else:
		match glyph:
			"dash":
				for i in [-1,0,1]:
					var a := p+Vector2(i*9,0)
					draw_polyline(PackedVector2Array([a+Vector2(-3,-9),a+Vector2(3,0),a+Vector2(-3,9)]),col,3.,true)
			"+":
				draw_rect(Rect2(p-Vector2(10,3),Vector2(20,6)),col)
				draw_rect(Rect2(p-Vector2(3,10),Vector2(6,20)),col)
			"fire","scan":
				draw_circle(p,r*.4,col,false,2.,true)
				for v in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
					draw_line(p+v*r*.27,p+v*r*.6,col,2.)
				draw_circle(p,3,col)
			"frag":
				for i in 6:
					draw_circle(p+Vector2.from_angle(i*PI/3.)*8.,3.6,col)
				draw_circle(p,3.6,col)
			_: _text(glyph,p+Vector2(0,6),19,col)
	if id == "med" and trip.touch:
		_text(str(trip.run.meds),p+Vector2(19,23),19)
	if key != "" and not trip.touch:
		_text(key,p+Vector2(0,r+17),15)


func _project(pos: Vector2, up: float) -> Vector2:
	var point := Vector3(pos.x,trip.run.height(pos)+up,pos.y)
	if trip.cam.is_position_behind(point):
		return Vector2(-1000,-1000)
	return trip.cam.unproject_position(point)*Vector2(w,h)/Vector2(trip.view.size)


func _walk() -> void:
	var run = trip.run
	if run.hurt > 2.51:
		draw_rect(Rect2(0,0,w,h),Color(RED,(run.hurt-2.51)*.5))
	for region in run.regions.values()+run.outcrops.values():
		var dist: float = run.pos.distance_to(region.pos)
		if dist > 25 or region.done:
			continue
		var p := _project(region.pos,1.8)
		# Keep the first harvest cue clear of the controls on uphill landings.
		if dist <= 12. and p.x > 105. and p.x < w-105. and p.y > -180.:
			p.y = maxf(p.y,164. if tall else 120.)
		if absf(p.x-w*.5)<103. and p.y>h*.42 and p.y<h*.69:
			p.y = h*.42
		if p.y < 115 or p.y > h-125 or p.x < 0 or p.x > w:
			continue
		var col := RED if region.guarded else (MINT if region.kind=="outcrop" else GOLD)
		var label: String = region.kind
		if region.has("resource"):
			label = region.resource.name
			if run.remaining(region.resource.id) == 0:
				label += "  ·  empty"
				col = DIM
		var caption := "%s   %d m" % [label.to_upper(),int(dist)]
		var margin := ThemeKit.CONSOLE.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x*.5+8.
		_text(caption,Vector2(clampf(p.x,margin,w-margin),p.y),18,col)
		draw_polyline(PackedVector2Array([p+Vector2(-6,7),p+Vector2(0,13),p+Vector2(6,7)]),col,2,true)
	for u in run.units:
		var height := 2.26 if u.heavy else 2.
		if u.has("species"):
			height = (3.17 if run.site=="mire" else 2.38)+u.leap
		var p := _project(u.pos,height)
		if u.has("species"):
			if u.wind>0. or u.travel>0.:
				_warning(u)
			if p.y>=70. and p.y<h-85. and p.x>64. and p.x<w-64.:
				var cue: String = u.species.attack if u.wind>0. else u.species.hunter
				_text(cue.to_upper(),p-Vector2(0,7),16,RED if u.wind>0. else WHITE)
		elif u.wind > 0:
			_text("!",p+Vector2(0,-10),25,RED)
		draw_rect(Rect2(p.x-20,p.y,40,4),INK)
		draw_rect(Rect2(p.x-20,p.y,40.*u.hp/u.max,3),RED)
	for item in trip.hits:
		_text(str(item[1]),_project(item[0]+run.base,2.52-item[2]),23,WHITE)
	draw_rect(Rect2(16,9,260,93),Color(INK,.62))
	var biome: Dictionary = run.atlas.biome(run.pos-run.base)
	_text(trip.body.name.to_upper()+"   /   "+biome.label.to_upper(),Vector2(145,32),16,WHITE)
	draw_line(Vector2(24,44),Vector2(266,44),GOLD,2)
	for i in 3:
		var x := 61.+i*83
		_text([str(run.mapped.size()),"%dm" % int(run.traveled),str(run.bay.pack_size(run))+"/"+str(run.bay.capacity())][i],Vector2(x,76),28,GOLD if i == 1 else WHITE)
		_text(["SITES","TREK","PACK"][i],Vector2(x,94),14)
	_circle(Vector2(w-53,52),28,"pause","II","ESC",WHITE)
	_circle(Vector2(w-124,52),27,"zoom","Z","VIEW",CYAN)
	var near: bool = run.bay.accessible(run)
	var tag: String = "Open jumper" if near else "Jumper  "+str(roundi(run.bay.distance(run)))+" m"
	_button("jumper",("" if tall or trip.touch else "J   ")+tag,Rect2(w-203 if tall else 16,148 if tall else 113,185,49),near)
	_radar(Vector2(84,174) if tall else Vector2(w-95,182))
	var hp_y := h-69. if not tall else h-132.
	draw_rect(Rect2(19,hp_y-19,168 if tall else 188,63),Color(INK,.73))
	var bar := 158. if not tall else 141.
	for i in 2:
		var p := Vector2(32,hp_y+i*25)
		var val: float = run.shield if i == 0 else run.hp
		_text("SHIELD" if i == 0 else "HEALTH",p,14,WHITE,false)
		_text(str(ceili(val)),p+Vector2(bar-8,0),16)
		draw_rect(Rect2(p+Vector2(0,4),Vector2(bar,5)),INK)
		draw_rect(Rect2(p+Vector2(0,4),Vector2(bar*val/(run.bay.shield_cap() if i==0 else 100),4)),CYAN if i == 0 else MINT)
	var center := Vector2(w*.5,h-51.)
	for i in 2:
		var r := Rect2(center+Vector2(-145+i*148,-28),Vector2(142,57))
		var active: bool = run.weapon == i
		var col := WHITE if active else DIM
		zones["one" if i == 0 else "two"] = r
		draw_rect(r,Color("090e20bc"))
		draw_line(r.position,r.position+Vector2(142,0),GOLD if active else DIM,2.)
		if run.bay.stowed[i]:
			_text("STORED",r.get_center()+Vector2(0,6),18,DIM)
			continue
		_text(str(run.magazine[i]),r.position+Vector2(26,32),29,col)
		_text(("C " if i==0 else "S ")+str(run.reserve[i])+" RES",r.position+Vector2(91,48),14,col)
		var a := r.position+Vector2(55,18)
		draw_rect(Rect2(a,Vector2(46,8)),col)
		draw_line(a+Vector2(42,4),a+Vector2(72,4),col,3 if i==0 else 6)
		draw_line(a+Vector2(11,4),a+Vector2(7,15),col,6)
		draw_line(a+Vector2(29,4),a+Vector2(31,15),col,6)
	if run.loading > 0:
		_text("RELOADING",center-Vector2(0,41),17,GOLD)
	var mobile: bool = trip.touch or tall
	var row := Vector2(w-58,h-124 if mobile else h-61)
	_circle(row,30,"med","+","Q   ×%d" % run.meds,MINT)
	_circle(row-Vector2(74,0),30,"grenade","frag","G",GOLD,run.grenade_cd)
	_circle(row-Vector2(148,0),30,"dash","dash","SHIFT",WHITE,run.dash_cd)
	if mobile:
		_circle(row-Vector2(19,100),47,"fire","fire","",WHITE)
		var base: Vector2 = trip.move_from/k if trip.move_id >= 0 else Vector2(99,h-273 if tall else h-213)
		draw_circle(base,60,Color(INK,.38))
		draw_circle(base,60,Color(WHITE,.48),false,2,true)
		draw_circle(base+trip.stick*44,21,Color(WHITE,.55))
	var label := ""
	if run.message_time > 0:
		label = run.message
	elif not run.nearby.is_empty() and not run.nearby.done:
		var box := Rect2(w*.5-142,h-190 if mobile else h-162,284,54)
		if mobile:
			box.position.y = h-357 if tall else h-144
		var prompt: String = "Scan "+run.nearby.kind.capitalize()
		if run.nearby.has("resource") and run.remaining(run.nearby.resource.id) > 0:
			prompt = "Gather "+run.nearby.resource.name
		_button("scan",("" if mobile else "E   /   ")+prompt,box,true)
	elif run.elapsed < 7.:
		label = "Left drag to move   ·   Right drag to look" if mobile else "WASD   Move     ·     Right drag   Look     ·     Space   Fire     ·     Esc   Return"
	if label != "":
		_text(label,Vector2(w*.5,128 if tall else 42),20,CYAN)


func _radar(p: Vector2) -> void:
	var run = trip.run
	draw_circle(p,60,Color(INK,.68))
	draw_circle(p,60,Color(WHITE,.57),false,1.4,true)
	draw_circle(p,30,Color(WHITE,.23),false,1.,true)
	var north := Vector2.UP.rotated(trip.yard.yaw)
	_text("N",p+north*67+Vector2(0,5),15)
	for region in run.regions.values()+run.outcrops.values():
		var offset: Vector2 = (region.pos-run.pos).rotated(trip.yard.yaw)
		if offset.length() > 54:
			continue
		draw_circle(p+offset,3.7,DIM if region.done else (RED if region.guarded else (MINT if region.kind=="outcrop" else GOLD)))
	for u in run.units:
		var offset: Vector2 = (u.pos-run.pos).rotated(trip.yard.yaw)
		if offset.length() < 54:
			draw_circle(p+offset,2.4,RED)
	for animal in run.herd:
		var offset: Vector2 = (animal.pos-run.pos).rotated(trip.yard.yaw)
		if offset.length()<54:
			draw_circle(p+offset,1.65,CYAN)
	var home: Vector2 = (run.base+run.bay.RAMP-run.pos).rotated(trip.yard.yaw)
	var dot := p+home.normalized()*clampf(home.length(),14.,54.)
	draw_rect(Rect2(dot-Vector2.ONE*4.,Vector2.ONE*8.),INK)
	draw_polyline(PackedVector2Array([dot+Vector2(0,-6),dot+Vector2(6,0),dot+Vector2(0,6),dot-Vector2(6,0),dot-Vector2(0,6)]),CYAN,2.,true)
	var dir: Vector2 = run.face.rotated(trip.yard.yaw)
	draw_colored_polygon(PackedVector2Array([p+dir*9,p-dir*5+dir.orthogonal()*5,p-dir*5-dir.orthogonal()*5]),CYAN)


func _warning(u: Dictionary) -> void:
	var run = trip.run
	var ring := PackedVector2Array()
	for j in 25:
		var point := _project(u.target+Vector2.from_angle(j*TAU/24.)*u.species.area,.09)
		if point.x < -900:
			return
		ring.append(point)
	var opacity: float = .47+.48*(1.-float(u.wind)/u.species.wind)
	draw_polyline(ring,Color(RED,opacity),3.,true)
	if run.site=="cinder":
		for side in [-1.,1.]:
			var edge: Vector2 = u.face.orthogonal()*u.species.area*side
			draw_line(_project(u.pos+edge,.09),_project(u.target+edge,.09),Color(RED,opacity),2.5,true)
	elif run.site=="mire" and u.travel>0:
		var t: float = 1.-u.travel/.49
		var orb := _project(u.pos.lerp(u.target,t),1.28*(1.-t)+1.85*sin(t*PI))
		draw_circle(orb,17,Color(MINT,.25))
		draw_circle(orb,8,MINT)


func _jumper() -> void:
	var run = trip.run
	var bay = run.bay
	var x := (w-524.)*.5 if tall else 38.
	var y := h-647. if tall else (h-626.)*.5
	var list: Array = bay.items(run.site)
	var item: Dictionary = list[bay.selection]
	var id: String = item.id
	var stock: int = bay.available(run,id)
	draw_rect(Rect2(x-14,y-8,552,638),Color("071121f5"))
	draw_rect(Rect2(x-14,y-8,552,3),CYAN)
	_text("JUMPER",Vector2(x,y+33),29,WHITE,false,true)
	_text(trip.body.name.to_upper()+"   /   "+("PRACTICE" if trip.practice else "CAMPAIGN"),Vector2(x+382,y+30),17,GOLD)
	for i in 5:
		var tab := Rect2(x+i*106,y+52,99,51)
		var key: String = bay.TABS[i]
		zones[key] = tab
		draw_rect(tab,Color("194562") if bay.page==i else Color("101f34"))
		if bay.page==i:
			draw_rect(Rect2(tab.position,Vector2(99,3)),CYAN)
		_text(["Storage","Gear","Armory","Forge","R&D"][i],tab.get_center()+Vector2(0,6),19,WHITE if bay.page==i else DIM)
	var mid := x+262.
	match bay.page:
		0:
			_text("MATERIAL",Vector2(x+8,y+139),16,DIM,false)
			_text("PACK     LOCKER     HOLD",Vector2(x+396,y+139),16,DIM)
			for i in list.size():
				var r := Rect2(x,y+150+43*i,524,40)
				var key: String = list[i].id
				zones["item_"+str(i)] = r
				draw_rect(r,Color("174357") if i==bay.selection else Color("122036"))
				_text(list[i].name,Vector2(x+11,r.position.y+26),19,WHITE,false)
				for j in 3:
					var count := int([run.pack,bay.locker,bay.cargo][j].get(key,0))
					_text(str(count),Vector2(x+307+j*86,r.position.y+26),19,MINT if count else DIM)
			_button("store","Store 1",Rect2(x,y+420,164,52))
			_button("withdraw","Take 1",Rect2(x+176,y+420,164,52))
			_button("store_all","Store all",Rect2(x+352,y+420,172,52),true)
			_text("Pack %d / %d    ·    Free cargo space %d" % [bay.pack_size(run),bay.capacity(),run.room-run.samples],Vector2(mid,y+500),18,CYAN)
		1:
			_text("SUIT    /    %.1f m/s" % bay.speed(),Vector2(mid,y+146),19,CYAN)
			_button("scout","Scout    /    %.1f m/s" % bay.speed(0),Rect2(x,y+169,524,57),bay.plans.get("rig",0)==0)
			_button("guard","Heavy    /    +25 shield    ·    %.1f m/s" % bay.speed(1),Rect2(x,y+238,524,57),bay.plans.get("rig",0)==1)
			_text("Health %d    ·    Shield %d / %d" % [run.hp,run.shield,bay.shield_cap()],Vector2(mid,y+351),20,WHITE)
			_text("Medkits   %d carried   /   %d stored" % [run.meds,bay.kits],Vector2(mid,y+392),19,MINT)
			_button("treat","Treat wounds, recharge and restock",Rect2(x,y+422,524,57),true)
		2:
			_text("Single weapon    /    +0.4 m/s" if true in bay.stowed else "Store a weapon to move 0.4 m/s faster",Vector2(mid,y+140),18,CYAN)
			for i in 2:
				var yy := y+158.+i*116.
				var gun: String = ["Carbine","Scattergun"][i]
				var tag := "   /   Active" if run.weapon==i else ("   /   Rack" if bay.stowed[i] else "")
				_button("carbine" if i==0 else "scatter",gun+tag,Rect2(x,yy,337,52),run.weapon==i)
				_button("rack"+str(i),"Retrieve" if bay.stowed[i] else "Store",Rect2(x+349,yy,175,52))
				_text("Clip %d   ·   Reserve %d/%d   ·   Locker %d" % [run.magazine[i],run.reserve[i],bay.reserve_cap(i),bay.ammo[i]],Vector2(mid,yy+85),18,WHITE)
			_button("unload","Store 1 clip",Rect2(x,y+390,256,51))
			_button("top_up","Take 1 clip",Rect2(x+268,y+390,256,51))
			_button("supply","Resupply carried weapons",Rect2(x,y+453,524,52),true)
		3,4:
			_text("SELECT MATERIAL" if bay.page==3 else "PROJECT 01    /    SELECT MATERIAL",Vector2(mid,y+144),18,CYAN)
			_button("previous","‹",Rect2(x,y+166,63,53))
			_button("next","›",Rect2(x+461,y+166,63,53))
			_text("%s   ×%d" % [item.name,stock],Vector2(mid,y+201),22,MINT if stock else GOLD)
			var source := "locker" if bay.locker.get(id,0)>0 else ("pack" if run.pack.get(id,0)>0 else "hold")
			var need := "Cost   1 from "+source if stock else "Gather a sample or select another material"
			_text("Research complete" if bay.page==4 and bay.plans.has(run.site) else need,Vector2(mid,y+254),18,DIM)
			if bay.page==3:
				_button("rounds","Forge 60 carbine and 16 scatter rounds",Rect2(x,y+283,524,56))
				_button("meds","Make 3 medkits",Rect2(x,y+352,524,56))
				_button("barrel","Barrel kit installed" if bay.plans.has("barrel") else "Forge barrel kit    /    +26% damage",Rect2(x,y+421,524,56),bay.plans.has("barrel"))
			else:
				var tech: Array = bay.TECH[run.site]
				var second: Array = bay.PROJECTS[run.site]
				var costs := PackedStringArray()
				for part in trip.Sortie.Atlas.EXTRAS[run.site]:
					costs.append("%s ×%d" % [part.name,bay.available(run,part.id)])
				_text(tech[1],Vector2(mid,y+286),18,MINT)
				var known: bool = bay.plans.has(run.site)
				_button("study",tech[0]+("   /   Installed" if known else "   /   Research"),Rect2(x,y+301,524,50),known)
				draw_line(Vector2(x,y+369),Vector2(x+524,y+369),Color(DIM,.37))
				_text(second[1],Vector2(mid,y+398),18,MINT)
				_text("1 each    "+"   ·   ".join(costs),Vector2(mid,y+427),17,DIM)
				var installed: bool = bay.plans.has(run.site+"_2")
				_button("advanced",second[0]+("   /   Installed" if installed else ("   /   Develop" if known else "   /   Locked")),Rect2(x,y+444,524,54),installed)
	var hint: String = "Practice only   /   No campaign changes" if trip.practice else "Return to orbit to save upgrades and cargo."
	_text(bay.note if bay.note!="" else hint,Vector2(mid,y+538),18,GOLD)
	_button("leave","Back outside",Rect2(x,y+559,252,55),true)
	_button("return","End practice" if trip.practice else "Return to orbit",Rect2(x+264,y+559,260,55))
