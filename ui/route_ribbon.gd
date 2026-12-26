extends Control
## A preview shares its bearing with the helm radar. Only the labelled action
## can change the course. Industry, combat and urgent messages take this space.
const FRAME := Vector2(408,96)
const ICE := Color("74ebff")
const GOLD := Color("ffc16a")
const WHITE := Color("edf8ff")
const DIM := Color("a8c5d9")
const ACTION := Rect2(239,10,120,76)
const Sortie := preload("res://surface/sortie.gd")
var console
var displayed := ""
var action := ""
var cycling := false
var unit := 1.


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func fit(screen: Vector2, left: float, right: float, strip, feed: Rect2) -> void:
	var top := 12.
	if strip.touch and screen.y>screen.x:
		for chip in strip.chips:
			top = maxf(top,chip.rect.end.y*strip.unit+16.)
		left = 28.
		right = screen.x-28.
		unit = minf(2.8,(right-left)/FRAME.x)
	else:
		unit = minf(1.24 if strip.touch else 1.,(right-left)/FRAME.x)
		if strip.touch:
			# Leave space for both rows of wing orders on a phone in landscape.
			for chip in strip.chips:
				unit = minf(unit,(chip.rect.position.y*strip.unit-top-4.)/FRAME.y)
			if unit<.86:
				top = feed.end.y+8.
				left = 12.
				right = 420.
				unit = 1.
	if unit<.74:
		hide()
		return
	size = FRAME*unit
	position = Vector2(clampf((screen.x-size.x)*.5,left,right-size.x),top).round()
	for chip in strip.chips:
		if Rect2(chip.rect.position*strip.unit,chip.rect.size*strip.unit).intersects(get_rect()):
			hide()
			return
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index!=MOUSE_BUTTON_LEFT or event.device==InputEvent.DEVICE_ID_EMULATION:
			return
	elif not event is InputEventScreenTouch:
		return
	if not event.pressed or not visible or Game.sim==null or Game.paused:
		return
	var p: Vector2 = event.position/unit
	if displayed!="" and displayed==console.route.get("id","") and action==console.route_mode:
		if cycling and (p.x<46 or p.x>362):
			console.browse(Game.sim,1 if p.x>362 else -1)
		elif ACTION.has_point(p):
			console.command.emit(action,displayed)
		elif console.preview!="":
			console.preview = ""
			console.read(Game.sim)
		else:
			console.command.emit("compass","")
	accept_event()


func _label(s: String, x: float, y: float, px: int, color: Color, centered := false, title := false) -> void:
	var f := ThemeKit.DISPLAY if title else ThemeKit.CONSOLE
	draw_set_transform(Vector2.ZERO)
	var at := Vector2(x,y)*unit
	px = roundi(px*unit)
	if centered:
		at.x -= f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	draw_string(f,at.round(),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*unit)


func _draw() -> void:
	if console==null or console.route.is_empty():
		return
	var world: Dictionary = console.route
	displayed = world.id
	action = console.route_mode
	cycling = Game.sim.helm.course.is_empty()
	var tint := ICE if action=="land" else GOLD
	var mouse := get_local_mouse_position()/unit
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*unit)
	var frame := PackedVector2Array([Vector2(0,0),Vector2(395,0),Vector2(408,13),Vector2(408,96),Vector2(13,96),Vector2(0,83)])
	draw_colored_polygon(frame,Color("041222ef"))
	frame.append(frame[0])
	draw_polyline(frame,Color(ICE,.6),1.3,true)
	draw_line(Vector2.ZERO,Vector2(93,0),ICE,3.)
	draw_line(Vector2(315,96),FRAME,tint,2.)
	for side in [-1,1]:
		var x: float = 204+side*182
		var hot: bool = not console.touch and absf(mouse.x-x)<22 and Rect2(Vector2.ZERO,FRAME).has_point(mouse)
		if cycling:
			draw_rect(Rect2(x-18,11,36,74),Color(ICE,.21 if hot else .07))
			draw_polyline([Vector2(x-side*4,37),Vector2(x+side*5,48),Vector2(x-side*4,59)],WHITE if hot else ICE,3.,true)
		else:
			for i in 5:
				draw_line(Vector2(x-6,31+9*i),Vector2(x+6,27+9*i),Color(tint,.56),3.)
	var center := Vector2(82,48)
	draw_texture_rect(SectorArt.texture(world.id),Rect2(52,18,60,60),false)
	for i in 32:
		var axis := Vector2.UP.rotated(i*TAU/32.)
		draw_line(center+axis*32,center+axis*(37 if i%4==0 else 34),Color(ICE,.68),1.2,true)
	var dir := Vector2.UP.rotated(console.offset_angle)
	draw_colored_polygon([center+dir*29,center+dir*38+dir.orthogonal()*5,center+dir*38-dir.orthogonal()*5],GOLD)
	var tag := "AUTOPILOT" if not cycling else ("PREVIEW   ×" if console.preview!="" else "DESTINATION")
	_label(tag,127,22,13,ICE)
	_label(world.name.to_upper(),126,45,17,WHITE,false,true)
	var angle := posmod(roundi(rad_to_deg(console.facing+console.offset_angle)+90),360)
	_label("%d m" % ceili(console.surface_range),127,66,17,WHITE)
	_label("%03d°   /   %s" % [angle,("PORT" if console.offset_angle<0 else "STBD") if absf(console.offset_angle)>.055 else "AHEAD"],127,85,14,DIM)
	var hover: bool = not console.touch and ACTION.has_point(mouse)
	draw_rect(ACTION,Color(tint,.25 if hover else .1))
	draw_rect(ACTION,Color(tint,.88 if hover else .49),false,1.)
	var caption: String = {"land":"Landing map","plot":"Plot course","cancel_course":"Cancel course"}[action]
	_label(caption,299,39,16,tint,true)
	var gap := maxf(0.,console.surface_range-Sortie.REACH)
	var detail := "%d m to go" % ceili(gap)
	if action=="land":
		detail = "In range"
	elif console.closing_speed>1.:
		var seconds := ceili(gap/console.closing_speed)
		detail = "~%d:%02d to range" % [seconds/60,seconds%60]
	_label(detail,299,62,14,WHITE,true)
