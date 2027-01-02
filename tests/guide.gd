extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _capture(label: String) -> void:
	for i in 4:
		await process_frame
	if DisplayServer.get_name()!="headless" and OS.has_environment("SHOT"):
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		var err := frame.save_png(OS.get_environment("SHOT")+"-"+label+".png")
		assert(err==OK)


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.menu._show_register()
	await _capture("register")
	var register = main.menu.register
	var button: Button
	for item in register.rail.get_children():
		if item is Button and item.text=="3D field guide":
			button = item
	assert(button and button.is_visible_in_tree())
	button.pressed.emit()
	var viewer = main.menu.root.get_child(-1)
	await _capture("armor")
	for tab in 7:
		viewer.selector.select(tab)
		viewer.selector.item_selected.emit(tab)
		viewer.choice.item_selected.emit(viewer.choice.item_count-1)
		assert(viewer.subject and viewer.choice.selected==viewer.choice.item_count-1)
		viewer._choose(viewer.choice.item_count)
		assert(viewer.choice.selected==0)
	viewer.selector.select(4)
	viewer._section(4)
	viewer._choose(viewer.tabs.environment.keys().find("hunter_mire"))
	var drag := InputEventScreenDrag.new()
	var press := InputEventScreenTouch.new()
	press.pressed = true
	viewer._drag(press)
	drag.relative = Vector2(32,-12)
	viewer._drag(drag)
	assert(viewer.subject.rotation.length()>.1)
	viewer._zoom(1.2)
	assert(viewer.zoom>1.)
	await _capture("creature")
	viewer.closed.emit()
	await process_frame
	assert(register.visible)
	print("PASS field guide")
	quit()
