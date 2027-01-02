extends SceneTree
## SHOT=/absolute/output/prefix godot --fixed-fps 60 -s tests/jumper_view.gd
var trip


func _initialize() -> void:
	call_deferred("_run")


func capture(label: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var file := OS.get_environment("SHOT")+"-"+label+".png"
	print(file)
	root.get_texture().get_image().save_png(file)


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.menu.planetfall.emit()
	trip = main.expedition
	Engine.time_scale = 0.
	trip.command("mire")
	trip.command("biome_1")
	trip.command("land")
	trip.descent = .04
	await capture("Launch")
	trip.descent = .21
	await capture("Orbit")
	trip.touchdown(true)
	trip.deployment = .33
	await capture("Approach")
	trip.deployment = .92
	await capture("Ramp")
	trip.command("skip")
	await capture("Walk")
	trip.command("jumper")
	for tab in ["storage","gear","armory","forge","lab"]:
		trip.command(tab)
		if tab=="gear":
			trip.command("guard")
		if tab=="armory":
			trip.command("rack1")
		await capture(tab)
	trip.command("return")
	trip.deployment = .39
	await capture("Liftoff")
	trip.command("skip")
	main.queue_free()
	await process_frame
	quit()
