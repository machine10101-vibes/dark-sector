class_name TouchPad
extends Control

## On-screen helm for a phone. The stick yaws and thrusts. Buttons cover the rest.

signal launch(def_id: String)
signal use_focus
signal zoom(direction: float)

var stick_center := Vector2.ZERO
var stick_radius := 70.0
var knob := Vector2.ZERO
var stick_down := false
var buttons: Array = []
var held: Dictionary = {}
var battle := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)


static func stick_cmd(offset: Vector2, radius: float) -> Dictionary:
	var cmd := {"thrust": 0.0, "retro": 0.0, "rot": 0.0}
	if radius <= 1.0:
		return cmd
	var nx := clampf(offset.x / radius, -1.0, 1.0)
	var ny := clampf(offset.y / radius, -1.0, 1.0)
	if ny < -0.35:
		cmd.thrust = 1.0
	elif ny > 0.35:
		cmd.retro = 1.0
	if nx < -0.35:
		cmd.rot = -1.0
	elif nx > 0.35:
		cmd.rot = 1.0
	return cmd


func fit(screen: Vector2, cluster_top: float, combat := false) -> void:
	battle = combat
	clear_helm()
	var room := maxf(160.0, cluster_top - 72.0)
	var finger := minf(ScreenKit.finger(), room / 4.4)
	finger = clampf(finger, 44.0, 168.0)
	stick_radius = finger * 1.05
	var gap := finger * 0.18
	size = screen
	position = Vector2.ZERO
	buttons.clear()
	var floor_y := cluster_top - gap
	stick_center = Vector2(gap + stick_radius, floor_y - stick_radius)
	if combat:
		stick_center.x += gap
		for i in 2:
			var x := stick_center.x + (i - 1) * stick_radius
			_button("L" if i == 0 else "R", Rect2(x, stick_center.y - stick_radius - finger, stick_radius - gap, finger * .8), "strafe_l" if i == 0 else "strafe_r")
		queue_redraw()
		return
	var gun := finger * 1.15
	var right := screen.x - gap
	var col := right - gun
	_button("Gun", Rect2(col, floor_y - gun, gun, gun), "fire")
	_button("Zoom +", Rect2(col, floor_y - gun - gap - finger * 0.62, gun, finger * 0.62), "zoom_in")
	_button("Zoom -", Rect2(col, floor_y - gun - gap * 2.0 - finger * 1.24, gun, finger * 0.62), "zoom_out")
	_button("Use", Rect2(col, floor_y - gun - gap * 3.0 - finger * 1.86, gun, finger * 0.62), "use")
	var left := stick_center.x + stick_radius + gap
	var mid := col - gap - left
	# Keep the centre clear for mining and targeting in landscape. Preserve
	# the two rows on narrow screens where this would shrink the hit areas.
	if screen.x > screen.y and mid >= finger * 6.7:
		var width := minf(finger * 1.68, (mid - gap * 4.) * .2)
		var labels := ["Strafe L", "Strafe R", "Probe", "Drone", "Boat"]
		var ids := ["strafe_l", "strafe_r", "probe", "drone", "boat"]
		for i in 5:
			var x := left + (width + gap) * i if i < 2 else col - (width + gap) * (5 - i)
			_button(labels[i], Rect2(x, floor_y - finger * .77, width, finger * .77), ids[i])
		queue_redraw()
		return
	var strafe_w := maxf(finger, (mid - gap) * 0.5)
	var row_y := floor_y - finger * 0.7
	_button("Strafe L", Rect2(left, row_y, strafe_w, finger * 0.7), "strafe_l")
	_button("Strafe R", Rect2(left + strafe_w + gap, row_y, strafe_w, finger * 0.7), "strafe_r")
	var tool_w := maxf(finger * 0.9, (mid - gap * 2.0) / 3.0)
	var tool_y := row_y - gap - finger * 0.7
	_button("Probe", Rect2(left, tool_y, tool_w, finger * 0.7), "probe")
	_button("Drone", Rect2(left + tool_w + gap, tool_y, tool_w, finger * 0.7), "drone")
	_button("Boat", Rect2(left + (tool_w + gap) * 2.0, tool_y, tool_w, finger * 0.7), "boat")
	queue_redraw()


func _button(label: String, rect: Rect2, id: String) -> void:
	buttons.append({"label": label, "rect": rect, "id": id})


func _process(_delta: float) -> void:
	_publish()


func _helm() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return {}
	var game = tree.root.get_node_or_null("/root/Game")
	if game == null:
		return {}
	return game.helm


func _publish() -> void:
	var helm := _helm()
	if helm.is_empty():
		return
	var cmd := stick_cmd(knob, stick_radius) if stick_down else {"thrust": 0.0, "retro": 0.0, "rot": 0.0}
	helm.thrust = float(cmd.thrust)
	helm.retro = float(cmd.retro)
	helm.rot = float(cmd.rot)
	helm.strafe = (-1.0 if held.get("strafe_l", false) else 0.0) + (1.0 if held.get("strafe_r", false) else 0.0)
	helm.fire = bool(held.get("fire", false))


func clear_helm() -> void:
	stick_down = false
	knob = Vector2.ZERO
	held.clear()
	var helm := _helm()
	if helm.is_empty():
		return
	helm.thrust = 0.0
	helm.retro = 0.0
	helm.rot = 0.0
	helm.strafe = 0.0
	helm.fire = false
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		clear_helm()


func _has_point(point: Vector2) -> bool:
	if point.distance_to(stick_center) <= stick_radius * 1.15:
		return true
	for button in buttons:
		var rect: Rect2 = button.rect
		if rect.has_point(point):
			return true
	return false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_pointer(event.position, event.pressed, event.index)
		accept_event()
	elif event is InputEventScreenDrag:
		_drag(event.position, event.index)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# Touch also arrives as a mouse event when mouse-from-touch is on.
		# Screen events already drove the pad, so a repeated mouse press is ignored
		# unless this is a real mouse on a narrow window.
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			_pointer(event.position, event.pressed, 0)
		accept_event()
	elif event is InputEventMouseMotion and stick_down and event.device != InputEvent.DEVICE_ID_EMULATION:
		_drag(event.position, 0)
		accept_event()


func _pointer(at: Vector2, pressed: bool, index: int) -> void:
	if pressed:
		if at.distance_to(stick_center) <= stick_radius * 1.15:
			stick_down = true
			knob = (at - stick_center).limit_length(stick_radius)
			set_meta("stick_index", index)
			queue_redraw()
			return
		for button in buttons:
			var rect: Rect2 = button.rect
			if rect.has_point(at):
				_press(str(button.id), true)
				set_meta("hold_" + str(button.id), index)
				queue_redraw()
				return
	else:
		if stick_down and int(get_meta("stick_index", -1)) == index:
			stick_down = false
			knob = Vector2.ZERO
		for button in buttons:
			var id := str(button.id)
			if held.get(id, false) and int(get_meta("hold_" + id, -1)) == index:
				_press(id, false)
		queue_redraw()
	_publish()


func _drag(at: Vector2, index: int) -> void:
	if stick_down and int(get_meta("stick_index", -1)) == index:
		knob = (at - stick_center).limit_length(stick_radius)
		queue_redraw()
		_publish()


func _press(id: String, down: bool) -> void:
	if id in ["strafe_l", "strafe_r", "fire"]:
		held[id] = down
		_publish()
		return
	if not down:
		return
	match id:
		"use":
			use_focus.emit()
		"probe":
			launch.emit("survey_probe")
		"drone":
			launch.emit("harvest_drone")
		"boat":
			launch.emit("")
		"zoom_in":
			zoom.emit(1.0)
		"zoom_out":
			zoom.emit(-1.0)


func _draw() -> void:
	if not visible:
		return
	draw_circle(stick_center, stick_radius, Color(0.02, 0.08, 0.12, 0.35))
	draw_arc(stick_center, stick_radius, 0, TAU, 48, Color("79edff99"), 2.0, true)
	draw_circle(stick_center + knob, stick_radius * 0.38, Color(0.23, 0.78, 0.9, 0.55))
	var font := ThemeKit.CONSOLE
	var font_size := int(clampf(stick_radius * 0.31, 14.0, 43.0))
	for button in buttons:
		var rect: Rect2 = button.rect
		var on := bool(held.get(str(button.id), false))
		if battle:
			var c := rect.get_center()
			draw_circle(c, rect.size.y * 0.5, Color("287589aa") if on else Color("102e4099"))
			var sign_x := -1 if button.id == "strafe_l" else 1
			var side := rect.size.y * .16
			draw_polyline([c + Vector2(-sign_x * side, -side), c + Vector2(sign_x * side, 0), c + Vector2(-sign_x * side, side)], Color("96dcea"), 2, true)
			continue
		draw_rect(rect, Color(0.08, 0.28, 0.36, 0.92) if on else Color(0.03, 0.09, 0.14, 0.82))
		draw_rect(rect, Color("3ec8e0"), false, 1.5)
		var label := str(button.label)
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, rect.position + Vector2((rect.size.x - width) * 0.5, rect.size.y * 0.64), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("e7f7ff"))
