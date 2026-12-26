extends SceneTree
## Exercise the rendered terrain across an origin shift, harvest and return.
var failed := false


func check(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		failed = true


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.menu.planetfall.emit()
	var trip = main.expedition
	trip.command("mire")
	trip.command("biome_2")
	trip.command("land")
	trip.command("skip")
	var field = trip.yard.terrain
	var run = trip.run
	check(field.tiles.size()==9 and field.ground.size()==25,"Bounded terrain")
	var source = run.regions[Vector2i.ZERO]
	var batch = field.harvest[Vector2i.ZERO]
	check(batch.size()==2 and batch[0].mesh.visible and batch[1].mesh.visible,"Initial deposits")
	var groups := 0
	for node in field.tiles[Vector2i.ZERO].get_children():
		if node is MultiMeshInstance3D:
			groups += 1
			for j in node.multimesh.instance_count:
				var p: Vector3 = node.multimesh.get_instance_transform(j).origin
				check(Vector2(p.x,p.z).distance_to(run.bay.PAD)>5.79,"Clear ramp")
	check(groups==2,"Upper canopy and understory instances")
	run.pos = source.pos
	run.tick(.01,Vector2.ZERO,Vector2.ZERO,false)
	run.scan()
	field.update(run)
	check(not batch[1].mesh.visible and batch[0].mesh.visible,"Only collected growth removed")
	run.pos = Vector2(14,0)
	for i in 5:
		run.tick(.05,Vector2.RIGHT,Vector2.ZERO,false)
		field.update(run)
	var print0: Vector4 = field.prints[0]
	check(print0.x>14. and print0.z>0.,"Footprint from movement")
	run.pos = Vector2(17,0)
	run._stream()
	trip.yard.update(run,trip.cam,.01,1.78)
	check(is_equal_approx(field.prints[0].x-run.base.x,print0.x),"Footprint stayed on ground")
	trip.command("zoom")
	trip.yard.update(run,trip.cam,.01,1.78)
	check(trip.cam.position.y-trip.yard.pilot.position.y>8.,"Tactical overview")
	trip.command("zoom")
	for point in [Vector2(128,32), Vector2.ZERO]:
		run.pos = run.base+point
		run._stream()
		trip.yard.update(run,trip.cam,.01,1.78)
		check(field.harvest.size()==9 and field.tiles.size()==9 and field.ground.size()==25,"Released distant cells")
		check(trip.cam.position.is_finite(),"Finite camera")
	check(not field.harvest[Vector2i.ZERO][1].mesh.visible,"Harvest persists after unloading")
	check(run.samples==1 and run.pack.get("lamp_lichen")==1,"One sample in pack")
	main.queue_free()
	await process_frame
	if not failed:
		print("FIELD ENVIRONMENT PASS")
	quit(1 if failed else 0)
