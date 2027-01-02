extends Control

## Each button covers a whole 3D berth and its name. Only the separate
## confirmation button is allowed to commission a hull.
signal confirmed(id: String)
signal cancelled
const ICE := Color("77eaff")
const GOLD := Color("ffbd6b")
const MUTED := Color("abc8db")
const NAMES := ["Hull", "Hold", "Yaw", "Gun"]
const CAPTION := 78.
var buttons: Array[Button] = []
var confirm := ThemeKit.primary("")
var back := ThemeKit.button("Back")
var description := ThemeKit.label("")
var selected := ""
var pending := false
var art: Texture2D
var stats: Dictionary
var detail: Rect2
var header: Rect2
var unit := 1.


func _ready() -> void:
	var group := ButtonGroup.new()
	for id in BerthWorld.HULLS:
		var hull: Dictionary = Game.defs.ships[id]
		var button := ThemeKit.button(hull.callsign)
		button.name = hull.callsign
		button.focus_mode = FOCUS_ALL
		button.toggle_mode = true
		button.button_group = group
		button.add_theme_font_override("font",ThemeKit.DISPLAY)
		for state in ["normal","hover","pressed","hover_pressed","disabled"]:
			button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		for state in ["font_pressed_color","font_hover_pressed_color"]:
			button.add_theme_color_override(state,ICE)
		button.pressed.connect(preview.bind(id))
		button.mouse_entered.connect(queue_redraw)
		button.mouse_exited.connect(queue_redraw)
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		buttons.append(button)
		add_child(button)
	add_child(description)
	add_child(back)
	add_child(confirm)
	back.focus_mode = FOCUS_ALL
	confirm.focus_mode = FOCUS_ALL
	back.pressed.connect(func(): cancelled.emit())
	confirm.pressed.connect(func():
		if not pending and is_visible_in_tree():
			confirmed.emit(selected)
	)
	preview(BerthWorld.HULLS[0])


func preview(id: String) -> void:
	if pending:
		return
	selected = id
	art = Silhouette.portrait(id)
	buttons[BerthWorld.HULLS.find(id)].button_pressed = true
	var hull: Dictionary = Game.defs.ships[id]
	stats = Fit.stats(Game.defs, {"class_id":id, "modules":[]})
	description.text = hull.select_blurb
	description.add_theme_color_override("font_color",Color("d8eaf4"))
	confirm.text = "Commission " + str(hull.callsign)
	queue_redraw()


func set_pending(active: bool, error := "") -> void:
	pending = active
	for button in buttons:
		button.disabled = active
	back.disabled = active
	confirm.disabled = active
	if active:
		confirm.text = "Commissioning…"
	else:
		preview(selected)
	if error != "":
		description.text = error
		description.add_theme_color_override("font_color",GOLD)


func _place(item: Control, area: Rect2, px: int) -> void:
	item.add_theme_font_size_override("font_size",roundi(px*unit))
	item.position = area.position.round()
	item.size = area.size.round()


func fit(screen: Vector2, stage: BerthWorld) -> void:
	size = screen
	var stacked := screen.aspect() < 1.15
	unit = minf(screen.x/492.,screen.y/760.) if stacked else minf(screen.x/952.,screen.y/470.)
	var gap := 14.*unit
	var inset := 20.*unit
	var width := minf(screen.x-2.*inset,610.*unit) if stacked else 444.*unit
	var x := (screen.x-width)*.5 if stacked else screen.x-inset-width
	var footer := screen.y-inset-68.*unit
	var height := clampf(screen.y*.41,310.*unit,440.*unit) if stacked else footer-gap-inset
	detail = Rect2(x,footer-gap-height,width,height)
	var left := x if stacked else inset
	var row_width := width if stacked else x-gap-inset
	var start := 138.*unit if stacked else screen.y*.30
	var end := detail.position.y-gap if stacked else screen.y-inset
	header = Rect2(left,0,row_width,start)
	var slot := row_width/buttons.size()
	var image_height := end-start-CAPTION*unit
	for i in buttons.size():
		var button := buttons[i]
		var rect := Rect2(left+i*slot+4.*unit,start,slot-8.*unit,end-start)
		for state in ["normal","hover","pressed","hover_pressed","disabled"]:
			button.get_theme_stylebox(state).content_margin_top = image_height-24.*unit
		_place(button,rect,21)
	# The stage and UI may have different resolutions on high-DPI phones.
	stage.berths = Rect2(Vector2(left,start)/screen,Vector2(row_width,image_height)/screen)
	_place(description,Rect2(x+18.*unit,detail.end.y-160.*unit,width-36.*unit,88.*unit),20)
	_place(back,Rect2(x,footer,114.*unit,68.*unit),22)
	_place(confirm,Rect2(x+126.*unit,footer,width-126.*unit,68.*unit),24)
	queue_redraw()


func _text(value: String, pos: Vector2, pixels: int, color: Color, width: float, display := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := ThemeKit.DISPLAY if display else ThemeKit.CONSOLE
	draw_string(font,pos.round(),value,align,width,roundi(pixels*unit),color)


func _draw() -> void:
	if selected == "" or detail.size.x <= 0.:
		return
	var u := unit
	var title := header.position+Vector2(0,header.size.y*.5)
	_text("COMMISSION",title-Vector2(0,31*u),18,GOLD,header.size.x)
	_text("Choose a mothership",title+Vector2(0,10*u),32,Color.WHITE,header.size.x,true)
	_text("Tap a ship to compare its loadout.",title+Vector2(0,46*u),21,MUTED,header.size.x)
	for i in buttons.size():
		var button := buttons[i]
		var area := button.get_rect()
		var active := button.button_pressed
		var ink := ICE if active else Color("548ba4") if button.is_hovered() else Color("34506a")
		draw_rect(area,Color("1b94c419") if active else Color("06162a21"))
		draw_rect(area,ink,false,maxf(1.,u))
		var caption := Rect2(area.position.x,area.end.y-CAPTION*u,area.size.x,CAPTION*u)
		draw_rect(caption,Color("0b3346ee") if active else Color("041223ed"))
		var role: String = Game.defs.ships[BerthWorld.HULLS[i]].role
		_text(role.to_upper(),caption.position+Vector2(0,62*u),16,ink if active else MUTED,caption.size.x,false,HORIZONTAL_ALIGNMENT_CENTER)
		if active:
			draw_rect(Rect2(area.position,Vector2(area.size.x,4*u)),ICE)
			var p := area.position+Vector2(16,22)*u
			draw_polyline([p,p+Vector2(6,6)*u,p+Vector2(18,-7)*u],ICE,3*u,true)
	var hull: Dictionary = Game.defs.ships[selected]
	draw_rect(detail,Color("041322f2"))
	draw_rect(detail,Color("31536b"),false,maxf(1.,u))
	var available := detail.size-Vector2(38,234)*u
	var extent := art.get_size()*minf(available.x/art.get_width(),available.y/art.get_height())
	draw_texture_rect(art,Rect2(detail.position+(detail.size-extent)*.5-Vector2(0,105*u),extent),false)
	var base := Vector2(detail.position.x+18*u,detail.end.y-174*u)
	_text(hull.callsign,base,29,Color.WHITE,150*u,true)
	_text(hull.class_name,base,21,ICE,detail.size.x-36*u,false,HORIZONTAL_ALIGNMENT_RIGHT)
	var values := [str(int(hull.hp)),str(int(stats.cargo_cap)),"%.0f°/s" % stats.yaw_deg,str(int(stats.gun.damage))]
	for i in 4:
		var col := (detail.size.x-36*u)/4.
		var at := base+Vector2(i*col,106*u)
		draw_line(at,at+Vector2(col-10*u,0),Color("416579"),maxf(1.,u))
		_text(NAMES[i].to_upper(),at+Vector2(0,23*u),16,MUTED,col)
		_text(values[i],at+Vector2(0,55*u),26,Color.WHITE,col)
