extends SceneTree
## Run with SHOT=/absolute/path/prefix and --fixed-fps 60 for a gallery of the 12 landings.
func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.menu.planetfall.emit()
	var trip = main.expedition
	Engine.time_scale = 0.
	for site in ["cinder","mire","vellum"]:
		trip.command(site)
		for i in 4:
			trip.command("biome_"+str(i))
			trip.touchdown()
			var name: String = trip.atlas.at_pin(trip.pin).label.replace(" ","-")
			for tick in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var file: String = OS.get_environment("SHOT")+"-"+site+"-"+name+".png"
			print(file)
			root.get_texture().get_image().save_png(file)
			trip.screen = "map"
			trip.view.remove_child(trip.yard)
			trip.yard.queue_free()
			trip.yard = null
			trip.select(trip.body)
	main.queue_free()
	await process_frame
	quit()
