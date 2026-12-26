extends SceneTree
## Touch-only expedition from the landing chart to extraction.
var failed := false
var trip
var hud


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failed = true


func settle() -> void:
	for i in 3:
		await process_frame


func finger(id: int, at: Vector2, down := true, cancel := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = at
	event.pressed = down
	event.canceled = cancel
	trip._input(event)


func drag(id: int, from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = id
	event.position = to
	event.relative = to-from
	trip._input(event)


func target(key: String) -> Vector2:
	check(hud.zones.has(key),"Missing "+key+" on "+trip.screen)
	return hud.zones.get(key,Rect2()).get_center()*hud.k


func tap(key: String) -> void:
	var at := target(key)
	finger(6,at)
	if is_instance_valid(trip) and not trip.is_queued_for_deletion():
		finger(6,at,false)
	await settle()


func check_layout() -> void:
	var frame := Rect2(0,0,hud.w,hud.h).grow(.5)
	for key in hud.zones:
		var zone: Rect2 = hud.zones[key]
		check(frame.encloses(zone),key+" clipped at "+str(root.size))
		if trip.screen=="walk":
			for other in hud.zones:
				if other!=key:
					check(not zone.intersects(hud.zones[other]),key+" overlaps "+other+" at "+str(root.size))


func _run() -> void:
	ScreenKit.pinned = "touch"
	root.size = Vector2i(390,844)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	Engine.time_scale = 0.
	main.menu.planetfall.emit()
	trip = main.expedition
	hud = trip.overlay
	await settle()
	check_layout()
	await tap("mire")
	var map := target("pin")
	finger(2,map)
	drag(2,map,map+hud.chart.size*hud.k*.25)
	finger(2,map,false)
	check(trip.pin.is_equal_approx(Vector2(90,-45)),"Drag chart pin")
	await tap("biome_1")
	await tap("land")
	await tap("skip")
	check(trip.screen=="walk" and trip.run.site=="mire","Land on Mire")
	check_layout()
	var left : Vector2 = hud.size*Vector2(.18,.53)
	var right : Vector2 = hud.size*Vector2(.63,.44)
	var second : Vector2 = hud.size*Vector2(.89,.44)
	var fire := target("fire")
	finger(1,left)
	drag(1,left,left-Vector2(0,90)*hud.k)
	finger(2,right)
	finger(3,second)
	var yaw: float = trip.yard.yaw
	drag(3,second,right.lerp(second,.35))
	check(trip.yard.distance>1.1 and trip.yard.yaw==yaw,"Pinch zoom independently of yaw")
	finger(2,right,false)
	drag(3,right.lerp(second,.35),right)
	check(trip.yard.yaw!=yaw and trip.orbit_id==3,"Remaining finger continues looking")
	finger(4,fire)
	trip._process(.07)
	check(trip.run.traveled>0 and trip.run.magazine[0]<30,"Move and fire together")
	finger(3,right,false)
	yaw = trip.yard.yaw
	drag(4,fire,fire+Vector2(38,0)*hud.k)
	check(trip.yard.yaw!=yaw,"Turn while firing")
	finger(4,fire,false,true)
	check(trip.fire_id<0 and trip.move_id==1,"Cancel only the firing finger")
	finger(4,fire)
	for size in [Vector2i(844,390),Vector2i(1024,768),Vector2i(360,740),Vector2i(740,360)]:
		root.size = size
		await settle()
		check(trip.screen=="walk" and trip.fire_id<0 and trip.stick.is_zero_approx() and trip.move_id<0,"Release input on rotation")
		check_layout()
	await tap("zoom")
	await tap("survey")
	check(trip.screen=="survey","Open scanner")
	await tap("resume")
	await tap("jumper")
	check(trip.screen=="jumper","Access ramp")
	for tab in trip.run.bay.TABS:
		await tap(tab)
		check(trip.run.bay.page==trip.run.bay.TABS.find(tab),"Select "+tab)
		check_layout()
	await tap("leave")
	var run = trip.run
	run.pos = run.regions[Vector2i.ZERO].pos
	run.tick(.01,Vector2.ZERO,Vector2.ZERO,false)
	await settle()
	check_layout()
	await tap("scan")
	check(run.pack.get("blue_resin",0)==1,"Touch gather once")
	await tap("pause")
	await tap("return" if not trip.practice else "exit")
	check(main.expedition==null,"Touch exit")
	main.queue_free()
	await process_frame
	ScreenKit.pinned = ""
	if not failed:
		print("MOBILE PLANETFALL PASS")
	quit(1 if failed else 0)
