extends SceneTree

var lab
var failures := 0
var launched: Dictionary


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error(label)


func tap(id: String) -> void:
	lab.buttons[id].pressed.emit()


func row(index: int, cancel: bool) -> void:
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = (lab.center + Vector2(-150,-75+35*index))*lab.unit
		event.pressed = down
		event.canceled = not down and cancel
		lab._gui_input(event)


func _run() -> void:
	root.size = Vector2i(1280,720)
	lab = load("res://ui/proving_range.gd").new()
	root.add_child(lab)
	lab.sortie.connect(func(settings): launched = settings)
	await process_frame
	for dims in [Vector2(1280,720),Vector2(760,1356),Vector2(760,1644),Vector2(1024,768)]:
		lab.size = dims
		lab._layout()
		tap("compare")
		var previous: int = lab.weapon
		row(0,true)
		check(lab.comparing and lab.weapon==previous,"cancelled touch")
		for index in 6:
			if not lab.comparing: tap("compare")
			row(index,false)
			check(not lab.comparing and lab.weapon==index,"equip comparison row")
	lab.size = Vector2(1280,720)
	lab._layout()
	var game = root.get_node("Game")
	for hull in lab.HULLS:
		tap(hull)
		for _range in 3:
			tap("Flak")
			tap("launch")
			game.begin_duel(launched)
			var sim = game.sim
			var enemy: Dictionary = sim.actors[0]
			var distance: float = enemy.pos.distance_to(sim.player.pos)
			check(absf(distance-launched.range_m)<.01,"trial distance")
			var shot: Dictionary = sim.trial_solution("flak",1.)
			var hp: float = enemy.hp
			sim.salvo._flak(sim,enemy.pos-sim.player.pos)
			check(absf(shot.hull-lab.shot.hull)<.001 and absf(hp-enemy.hp-shot.hull)<.001,"flak, forecast and trial damage agree")
			tap("distance")
		for _kit in 3:
			for key in lab.ORDER:
				tap("reset")
				tap(key)
				lab.bearing = PI*.5
				lab._refresh()
				tap("tune")
				var required: float = lab.Model.LIMIT[key]
				check(lab.weapon==3 and lab.shot.module>=required,"tuned arc disables "+key)
				if lab.charge>0:
					var lower: Dictionary = lab.Model.solve(hull,lab.bearing,"arc",lab.Model.arc_damage(lab.charge-.25),lab.kit,key)
					check(lower.module<required,"minimum charge")
				tap("fire")
				var hurt: float = lab.dummy.hp
				check(lab.Model.disabled(lab.dummy,key),"offline "+key)
				tap("patch")
				check(lab.dummy.hp==hurt and lab.dummy.trauma.is_empty(),"repair system only")
				tap("undo")
				check(lab.Model.disabled(lab.dummy,key),"undo repair")
				tap("inspect")
				check(lab.inspecting and not lab.target.visible,"inspection mode")
				tap("launch")
				tap("inspect")
				lab.restore(launched)
				check(lab.inspecting and lab.hits==1,"restore inspection")
				tap("inspect")
			tap("kit")
	tap("kestrel")
	tap("reset")
	tap("Core")
	tap("Main battery")
	var hp: float = lab.dummy.hp
	tap("burst")
	check(lab.hits==3 and lab.dummy.hp==hp-27 and lab.history.size()==1,"three hits, one history entry")
	tap("distance")
	tap("flip")
	tap("Flak")
	tap("undo")
	check(lab.weapon==0 and is_equal_approx(lab.bearing,PI*.5) and lab.range_index==0 and lab.dummy.hp==hp,"full undo")
	lab.dummy.hp = 1.
	tap("burst")
	check(lab.dummy.hp==0. and lab.hits==1,"burst stops at destruction")
	tap("drill")
	tap("Flak")
	tap("fire")
	check(lab.failed and lab.reason=="Plate stopped shot" and lab.buttons.patch.disabled and lab.buttons.burst.disabled,"drill controls")
	tap("undo")
	check(not lab.failed and lab.reason=="" and lab.stage==0,"resume drill")
	for key in lab.ORDER:
		tap("tune")
		tap("fire")
	check(lab._finished() and not lab.failed,"tuned drill success")
	if not failures: print("RANGE FLIGHT PASS")
	quit(int(failures>0))
