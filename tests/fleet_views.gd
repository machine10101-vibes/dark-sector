extends SceneTree

## Check the actual menu after Godot resolves the wrapped labels' minimum sizes.
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _settle() -> void:
	for i in 5:
		await process_frame


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _settle()
	var menu = main.menu
	var defs: Dictionary = root.get_node("Game").defs
	menu._show_register()
	await _settle()
	var register = menu.register
	_check(root.get_visible_rect().encloses(register.get_global_rect()), "Fleet register clipped")
	for id in defs.ships.keys() + defs.craft.keys():
		_check(register.buttons.has(id), "No register entry for " + id)
		if not register.buttons.has(id):
			continue
		register.buttons[id].pressed.emit()
		await process_frame
		_check(register.plate.image == Silhouette.portrait(id), "Wrong portrait for " + id)
		register.toggle.pressed.emit()
		await process_frame
		_check(register.plate.image == Silhouette.texture(id), "Wrong top view for " + id)
		register.toggle.pressed.emit()
	register.closed.emit()
	_check(menu.root_box.visible and not register.visible, "Back must return to the menu")
	menu._show_select()
	await _settle()
	_check(root.get_visible_rect().encloses(menu.select_box.get_global_rect()), "Keel selector clipped")
	if failures == 0:
		print("FLEET VIEWS PASS")
	quit(failures)
