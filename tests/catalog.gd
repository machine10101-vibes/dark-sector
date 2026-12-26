extends SceneTree
## With --resolution 1920x1080 --fixed-fps 60 and SHOT set, export transparent
## catalog previews. Headless mode validates the complete model hierarchy.
func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var art = load("res://ui/specimens.gd").new()
	var tabs: Dictionary = Serde.load_json("res://data/guide.json")
	var capture := DisplayServer.get_name()!="headless" and OS.has_environment("SHOT")
	var prefix := OS.get_environment("SHOT")
	root.transparent_bg = true
	if capture:
		root.msaa_3d = Viewport.MSAA_2X
	art.studio(root)
	var count := 0
	var failed := false
	for tab in tabs:
		if OS.has_environment("ONLY") and not tab in OS.get_environment("ONLY").split(","):
			continue
		for id in tabs[tab]:
			if OS.has_environment("ITEMS") and not id in OS.get_environment("ITEMS").split(","):
				continue
			var specimen = art.exhibit(root,tab,id)
			if not specimen or not specimen.scale.is_finite():
				push_error(str(id))
				failed = true
				continue
			if capture:
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				var occupied := image.get_used_rect()
				if occupied.size.x<40 or occupied.size.y<40:
					push_error("Empty image "+id)
					failed = true
				if image.save_webp(prefix+"-"+tab+"-"+id+".webp",true,.94)!=OK:
					failed = true
				print("FRAME ",tab," ",id)
			count += 1
			specimen.free()
		print(tab," ",count)
	art.dispose()
	if not OS.has_environment("ONLY") and not OS.has_environment("ITEMS") and count!=217:
		failed = true
	print("FAIL" if failed else "PASS"," catalog ",count)
	quit(1 if failed else 0)
