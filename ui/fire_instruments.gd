extends RefCounted

# Shared symbols and cut-metal framing for the range and combat instruments.
static func plate(ci: CanvasItem, box: Rect2, ink: Color, hot := false) -> void:
	var a := box.position
	var b := box.end
	var cut := minf(11.,box.size.y*.22)
	var rim := PackedVector2Array([a+Vector2(cut,0),Vector2(b.x,a.y),
		b-Vector2(0,cut),b-Vector2(cut,0),Vector2(a.x,b.y),a+Vector2(0,cut)])
	var top := Color("12283df7").lerp(ink,.27 if hot else .035)
	var base := Color("040c17f7").lerp(ink,.10 if hot else .0)
	ci.draw_polygon(rim,PackedColorArray([top,top,base,base,base,top]))
	rim.append(rim[0])
	ci.draw_polyline(rim,Color(ink,.9 if hot else .36),1.,true)
	ci.draw_line(rim[5],rim[0],ink,2.,true)
	ci.draw_line(rim[0],rim[0]+Vector2(box.size.x*.24,0),ink,1.6,true)
	ci.draw_line(rim[2],rim[3],Color(ink,.76),1.6,true)
	if box.size.y >= 40.:
		ci.draw_line(a+Vector2(cut,3),Vector2(b.x-3,a.y+3),Color(ink,.13),1.)
		ci.draw_line(Vector2(a.x+4,b.y-3),b-Vector2(cut,3),Color(ink,.11),1.)


static func hull(ci: CanvasItem, id: String, rect: Rect2) -> void:
	var tex := Silhouette.texture(id)
	var extent := tex.get_size()
	var scale := minf(rect.size.x/extent.x,rect.size.y/extent.y)
	var r := Rect2(rect.get_center()-extent*scale*.5,extent*scale)
	ci.draw_texture_rect(tex,Rect2(r.position+Vector2(1,2),r.size),false,Color("020608ce"))
	ci.draw_texture_rect(tex,r,false,Color(1.3,1.35,1.39))


static func icon(ci: CanvasItem, action: String, at: Vector2, ink: Color) -> void:
	match action:
		"lock":
			ci.draw_arc(at, 9, 0, TAU, 28, ink, 1.7, true)
			ci.draw_circle(at, 2, ink)
			for i in 4:
				var axis := Vector2.from_angle(i * PI * 0.5)
				ci.draw_line(at + axis * 6, at + axis * 13, ink, 1.7, true)
		"aegis":
			ci.draw_polyline([at + Vector2(0, -12), at + Vector2(10, -8), at + Vector2(8, 5), at + Vector2(0, 12), at + Vector2(-8, 5), at + Vector2(-10, -8), at + Vector2(0, -12)], ink, 2, true)
			ci.draw_line(at + Vector2(0, -7), at + Vector2(0, 7), ink, 1.5, true)
		"boost":
			for i in 2:
				var tip := at + Vector2(-1 + 9 * i, 0)
				ci.draw_polyline([tip + Vector2(-7, -10), tip, tip + Vector2(-7, 10)], ink, 2.5, true)
		"pivot":
			for sign_x in [-1, 1]:
				var p: Vector2 = at + Vector2(3, 4) * sign_x
				ci.draw_line(p - Vector2(11, -6), p + Vector2(11, -6), ink, 3, true)
		"broadside":
			for i in 3:
				var p := at + Vector2(0, (i-1)*8)
				ci.draw_colored_polygon([p+Vector2(-8,5), p+Vector2(0,-2), p+Vector2(10,-5), p+Vector2(3,1)], ink)
		"starfall":
			for i in [-1, 0, 1]:
				ci.draw_line(at+Vector2(i*12, -12), at+Vector2(0, 7), ink, 2, true)
			ci.draw_arc(at+Vector2(0, 7), 6, 0, TAU, 24, ink, 1.6, true)
		"seeker":
			for i in 3:
				var tip := at + Vector2(9 - 4 * absi(i - 1), (i - 1) * 8)
				ci.draw_line(tip - Vector2(15, 0), tip, ink, 2.2, true)
				ci.draw_colored_polygon([tip + Vector2(5, 0), tip + Vector2(-1, 3.5), tip + Vector2(-1, -3.5)], ink)
		"flak":
			ci.draw_arc(at + Vector2(-13, 0), 15, -0.75, 0.75, 14, ink, 1.6, true)
			ci.draw_arc(at + Vector2(-13, 0), 24, -0.7, 0.7, 16, ink, 1.6, true)
			for i in [-1, 0, 1]:
				ci.draw_circle(at + Vector2(-13, 0) + Vector2.from_angle(i * 0.42) * 19.5, 1.9, ink)
		"arc":
			ci.draw_polyline([at+Vector2(-11,12), at+Vector2(1,-3), at+Vector2(-6,-2), at+Vector2(12,-12), at+Vector2(1,3), at+Vector2(7,2), at+Vector2(-11,12)], ink, 1.6, true)
