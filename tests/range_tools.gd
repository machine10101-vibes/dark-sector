extends SceneTree

var failures := 0
var lab
const Model := preload("res://world/penetration.gd")


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func tap(id: String) -> void:
	lab.buttons[id].pressed.emit()


func _run() -> void:
	root.size = Vector2i(1280,720)
	lab = load("res://ui/proving_range.gd").new()
	root.add_child(lab)
	await process_frame
	for dims in [Vector2(1280,720),Vector2(760,1310),Vector2(760,1644),Vector2(1024,768)]:
		lab.size = dims
		lab._layout()
		var used := []
		for button in lab.buttons.values():
			var area: Rect2 = button.get_rect()
			check(lab.get_rect().encloses(area),"out of bounds "+button.text)
			for prior in used:
				check(not prior.get_rect().intersects(area),"overlap "+button.text+" and "+prior.text+" at "+str(dims))
			used.append(button)
	lab.size = Vector2(1280,720)
	lab._layout()
	for id in lab.HULLS:
		tap(id)
		for k in 3:
			for key in Model.CENTERS:
				tap(key)
				for i in lab.NAMES.size():
					var s: Dictionary = lab._forecast(i)
					var actor: Dictionary = lab.dummy.duplicate(true)
					var live := Model.hit(actor,lab.bearing,Model.ROUNDS[i],lab._power(i),key)
					check(s.system == live.system and s.hull == live.hull and s.module == live.module,"preview parity")
				tap("best")
				check(lab.shot.system == key and lab.shot.module > 0.,"direct bearing")
				var angle: float = lab.bearing
				tap("flip")
				check(is_equal_approx(absf(angle_difference(lab.bearing,angle)),PI),"opposite bearing")
			tap("kit")
	tap("anvil")
	tap("kit")
	tap("Core")
	lab.bearing = PI
	lab._refresh()
	check(lab._outcome() == "MASKED","drive blocks core")
	tap("fire")
	check(lab._outcome() == "OFFLINE" and lab.receipt != "","spent system")
	tap("compare")
	check(lab.comparing,"compare opens")
	tap("compare")
	tap("undo")
	check(lab.hits == 0 and lab.dummy.trauma.is_empty() and lab.buttons.undo.disabled,"undo restores target")
	tap("drill")
	tap("Flak")
	tap("fire")
	check(lab.failed and lab._finished(),"drill failure")
	tap("fire")
	check(not lab.failed and lab.hits == 0,"retry")
	tap("Arc lance")
	lab.bearing = PI/2.
	lab._refresh()
	for key in lab.ORDER:
		check(lab.aim == key,"sequential target")
		tap("fire")
	check(lab.stage == 3 and lab._finished() and not lab.failed,"three clean hits")
	tap("undo")
	check(lab.stage == 2 and not lab._finished(),"reopen drill")
	tap("probe")
	var saves := []
	lab.sortie.connect(func(state): saves.append(state))
	tap("launch")
	tap("reset")
	lab.restore(saves[0])
	check(lab.stage == 2 and lab.hits == 2 and not lab.probe,"return from trial")
	tap("undo")
	check(lab.stage == 1 and lab.hits == 1,"restored history")
	tap("drill")
	tap("probe")
	lab.yaw = -PI*.5
	lab.pitch = .18
	lab._refresh()
	for key in Model.CENTERS:
		var point: Vector2 = lab._tag(key).get_center()
		check(lab._over_label(point),"tap region")
		lab._pick_system(point)
		check(lab.aim == key,"tap label "+key)
	lab._probe_at(lab.center+Vector2.from_angle(lab.yaw+.01)*lab.radius)
	check(is_zero_approx(lab.bearing),"cardinal snap")
	var key_event := InputEventKey.new()
	key_event.keycode = KEY_RIGHT
	key_event.pressed = true
	key_event.shift_pressed = true
	lab._unhandled_key_input(key_event)
	check(is_equal_approx(rad_to_deg(lab.bearing),1.),"fine aim")
	if failures == 0:
		print("RANGE TOOLS PASS")
	quit(int(failures>0))
