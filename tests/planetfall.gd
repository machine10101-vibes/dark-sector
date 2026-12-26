extends SceneTree
const Sortie := preload("res://surface/sortie.gd")
var failed := false


func _initialize() -> void:
	call_deferred("_exercise")


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func _exercise() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var game = root.get_node("Game")
	await process_frame
	main.menu.planetfall.emit()
	var t = main.expedition
	check(game.mode == "surface" and t.practice and game.sim == null,"Practice is isolated")
	t.command("mire")
	t.command("biome_2")
	check(t.atlas.at_pin(t.pin).id == "lamp_lichen","Biome shortcut")
	t.command("reset")
	check(t.pin == Vector2.ZERO,"Spaceport pin")
	t.pin = Vector2(23,14)
	t.command("land")
	t.command("skip")
	await process_frame
	check(t.run.site == "mire" and not t.run.pad,"Custom landing point")
	var finger := InputEventScreenTouch.new()
	finger.position = Vector2(221,326)
	finger.index = 1
	finger.pressed = true
	t._input(finger)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = Vector2(221,140)
	t._input(drag)
	t._process(.1)
	check(t.run.pos.y < 5,"Touch movement")
	t.command("pause")
	t.command("exit")
	await process_frame
	check(game.mode == "menu" and game.sim == null and main.menu.visible,"Practice exit")
	main._on_start("kestrel")
	var sim = game.sim
	var cinder: Dictionary = sim.planet("cinder")
	main.approach_planet("vellum")
	check(game.mode == "sector" and sim.helm.course.get("id") == "vellum","Distant planet sets course")
	sim.player.pos = cinder.pos + Vector2(1450,0)
	sim.focus = {}
	main.hud._open("dossier")
	main.hud.ship_log.land.pressed.emit()
	t = main.expedition
	check(game.mode == "surface" and not t.practice,"Dossier launches campaign")
	t.touchdown()
	var time: float = sim.time
	await process_frame
	check(sim.time == time,"Ship held during exploration")
	t.command("pause")
	t.command("exit")
	await process_frame
	check(game.mode == "sector" and main.sector.visible and main.hud.visible,"Discard and return")
	var run := Sortie.new(cinder)
	for i in 60:
		run.tick(.05,Vector2.UP,Vector2.ZERO,false)
		if not run.nearby.is_empty():
			run.scan()
	check(run.samples == 1 and run.mapped.size() == 1,"Sample once")
	var before := int(sim.deposits.cinder)
	check(run.settle(sim) == "" and before == sim.deposits.cinder,"No early settlement")
	run.result = "orbit"
	check(run.settle(sim) == "ok" and sim.deposits.cinder == before-1,"Transfer collected amount")
	check(run.settle(sim) == "" and sim.scans.cinder.layers.crust.known,"One settlement")
	for body in sim.planets:
		if not body.has("radius_km"):
			continue
		var walker := Sortie.new(body)
		var original := walker.height(Vector2(7,55))
		for i in 660:
			walker.tick(.05,Vector2.UP,Vector2.ZERO,true)
			walker.events.clear()
		check(walker.traveled > 145 and walker.regions.size()==9,"Stream past pad and stay bounded")
		check(is_equal_approx(original,walker.height(walker.base+Vector2(7,55))),"Stable height across origin shifts")
		check(walker.coordinates().y > 0 and walker.origin.y < -3,"Planetary latitude")
		var idle := Sortie.new(body)
		var count := idle.units.size()
		for i in 300:
			idle.tick(.1,Vector2.ZERO,Vector2.ZERO,false)
		check(idle.units.size()==count and idle.hp==100 and idle.result=="","No timed attacks")
		var guard := Sortie.new(body)
		guard.result = "down"
		check(guard.settle(sim) == "","No rewards from a rescue")
	var ice := Sortie.new(sim.planet("vellum"))
	ice.samples = 1
	ice.result = "orbit"
	check(ice.settle(sim) == "ok" and sim.pdo_alert,"Protected extraction still raises heat")
	main.queue_free()
	await process_frame
	if not failed:
		print("PLANETFALL PASS")
	quit(1 if failed else 0)
