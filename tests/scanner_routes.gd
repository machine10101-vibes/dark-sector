extends "res://tests/field_ops.gd"
## Exercise the same touch dispatch as the field operations suite.


func _run() -> void:
	var tones = load("res://audio/tones.gd").new()
	root.add_child(tones)
	trip = load("res://surface/expedition.gd").new()
	root.add_child(trip)
	Engine.time_scale = 0.
	trip.open("",tones)
	trip.command("mire")
	trip.command("biome_1")
	trip.touchdown()
	await redraw()
	var run = trip.run
	var nav = trip.nav
	var hud = trip.overlay
	trip.yard.yaw = .88
	for dimensions in [Vector2i(390,844),Vector2i(844,390),Vector2i(1280,720)]:
		root.size = dimensions
		await redraw()
		await tap("survey")
		await tap("more")
		await tap("previous")
		check(nav.page==0,"Reverse page")
		for span in [32,96,64]:
			await tap("range")
			check(nav.SCALES[nav.scale_index]==span,"Scale cycle")
		for aligned in [true,false]:
			await tap("north")
			check(nav.north_up==aligned,"Orientation switch")
			await tap("waypoint")
			var offset := Vector2(24,-16)
			var point: Vector2 = offset.rotated(0. if aligned else trip.yard.yaw)
			trip._press(5,(hud.scope_center+point*hud.scope_radius/64.)*hud.k)
			trip._lift(5)
			check(nav.pin.get("kind")=="pin" and nav.delta(run,nav.pin).is_equal_approx(offset),"Waypoint transform")
		var original: Vector2 = run.pos
		run.pos += Vector2(24,-16)
		nav.objective(run)
		check(nav.pin.is_empty(),"Arrival clears pin")
		run.pos = original
		await tap("threat")
		check(nav.pin.has("enemy"),"Hunter lock")
		var closest := INF
		var target := {}
		for unit in run.units:
			if original.distance_to(unit.pos)<closest:
				closest = original.distance_to(unit.pos)
				target = unit
		check(target.id==nav.pin.get("enemy"),"Nearest hostile chosen")
		var prior: Vector2 = target.pos
		target.pos += Vector2.ONE
		check(nav.objective(run).at==target.pos-run.base,"Moving target")
		target.pos = prior
		var health = target.hp
		target.hp = 0
		nav.objective(run)
		check(nav.pin.is_empty(),"Dead target released")
		target.hp = health
		await tap("plan")
		for id in ["pin_4","pin_0","pin_3","pin_0","undo"]:
			await tap(id)
		var order: Array = nav.draft.duplicate()
		check(order==[nav.signals[4],nav.signals[0],nav.signals[3]],"Undo removal preserves order")
		await tap("optimize")
		check(nav.distance(run,nav.draft)<=nav.distance(run,order),"Return included")
		if nav.draft!=order:
			await tap("undo")
			check(nav.draft==order,"Undo shortest")
		await tap("save_route")
		await tap("start_route")
		await tap("survey")
		await tap("plan")
		check(nav.draft==order,"Edit current stops")
		await tap("pin_0")
		await tap("cancel_plan")
		check(nav.route==order+[nav.home(run)],"Cancel preserves route")
		await tap("skip_stop")
		check(nav.route.front()==order[1] and not run.mapped.has(order[0].tile),"Skip without rewards")
		run.mapped[order[0].tile] = true
		await tap("load_route")
		check(nav.draft==order.slice(1),"Restore only pending stops")
		run.mapped.erase(order[0].tile)
		await tap("survey_run")
		var kinds := {}
		for item in nav.draft:
			check(item.kind!="guard" and not kinds.has(item.kind),"Unique unguarded types")
			kinds[item.kind] = true
		check(kinds.size()==3,"Full survey")
		run.room = 1
		await tap("haul")
		check(nav.draft.size()==1 and nav.draft.front().has("material"),"One cargo space")
		run.room = 99
		run.samples = run.bay.capacity()-2
		await tap("haul")
		check(nav.draft.size()==2,"Two pack slots")
		var previous: Array = nav.draft.duplicate()
		run.samples += 2
		await tap("haul")
		check(nav.draft==previous and nav.note=="No cargo space","Keep draft if full")
		run.samples = 0
		await tap("cancel_plan")
		await tap("clear_pin")
	var id: String = nav.signals[0].material
	run.stocks[run.Atlas.stock_key(run.site,id)] = 1
	nav.begin(run)
	nav.suggest(run,true)
	check(nav.draft.filter(func(item): return item.material==id).size()==1,"Respect finite stock")
	trip.queue_free()
	tones.queue_free()
	await process_frame
	if not failed:
		print("SCANNER ROUTES PASS")
	quit(1 if failed else 0)
