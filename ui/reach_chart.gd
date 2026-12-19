extends Control

## Guild chart. Signed-in edits add and remove worlds, deposits and NPCs on a tiled map of the Reach.
signal changed
signal closed

var gate: Control
var work: Control
var map
var side_panel: PanelContainer
var side_scroll: ScrollContainer
var list: ItemList
var note: Label
var who: Label
var search: LineEdit
var name_edit: LineEdit
var x_edit: LineEdit
var y_edit: LineEdit
var radius_edit: LineEdit
var size_edit: LineEdit
var units_edit: LineEdit
var email_edit: LineEdit
var current_edit: LineEdit
var next_edit: LineEdit
var confirm_edit: LineEdit
var kind_pick: OptionButton
var style_pick: OptionButton
var material_pick: OptionButton
var class_pick: OptionButton
var team_pick: OptionButton
var moon_box: CheckButton
var ring_box: CheckButton
var add_button: Button
var apply_button: Button
var remove_button: Button
var restore_button: Button
var account_button: Button
var copy_button: Button
var undo_button: Button
var rocks_button: Button
var near_button: Button
var tally: Label
var undo_doc: Dictionary = {}
var has_undo := false
var list_focus := "all"
var focus_buttons := {}
var mode_buttons := {}
var field_boxes := {}
var mode := "environments"
var selected := ""
var filling := false
var login_email: LineEdit
var login_password: LineEdit
var login_error: Label


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("070910"))


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or side_panel == null or side_scroll == null:
		return
	if not (event is InputEventMouseButton) or not event.pressed:
		return
	var button := event as InputEventMouseButton
	var up := button.button_index == MOUSE_BUTTON_WHEEL_UP
	var down := button.button_index == MOUSE_BUTTON_WHEEL_DOWN
	if not up and not down:
		return
	if not side_panel.get_global_rect().has_point(button.position):
		return
	var bar := side_scroll.get_v_scroll_bar()
	var next := int(side_scroll.scroll_vertical) + (-64 if up else 64)
	side_scroll.scroll_vertical = clampi(next, 0, int(bar.max_value))
	get_viewport().set_input_as_handled()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = ThemeKit.build()
	_build_gate()
	_build_work()
	resized.connect(_fit)
	resized.connect(queue_redraw)
	visibility_changed.connect(_on_show)


func open() -> void:
	show()
	_on_show()


func _on_show() -> void:
	if not visible:
		return
	var signed := ReachLedger.session != ""
	gate.visible = not signed
	work.visible = signed
	if signed:
		email_edit.text = ReachLedger.session
		_reload()
	_fit()


func _fit() -> void:
	gate.position = Vector2.ZERO
	gate.size = size
	work.position = Vector2.ZERO
	work.size = size
	if gate.get_child_count() == 0:
		return
	var card: Control = gate.get_child(0)
	card.size = Vector2(460, 390)
	card.position = (size - card.size) * 0.5


func _build_gate() -> void:
	gate = Control.new()
	gate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gate)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 300)
	gate.add_child(card)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	box.add_child(ThemeKit.label("REACH CHART", 28))
	box.add_child(ThemeKit.label("The guild account keeps the record.", 14, Color("b7ab96")))
	box.add_child(ThemeKit.label("It does not fly the keel.", 14, Color("b7ab96")))
	login_email = _line("Email", false)
	login_password = _line("Password", true)
	box.add_child(_labeled("Email", login_email))
	box.add_child(_labeled("Password", login_password))
	login_error = ThemeKit.label("", 13, Color("ff8770"))
	box.add_child(login_error)
	var submit := ThemeKit.button("Open the chart")
	submit.pressed.connect(_submit_login)
	box.add_child(submit)
	var back := ThemeKit.button("Back")
	back.pressed.connect(func(): closed.emit())
	box.add_child(back)
	login_password.text_submitted.connect(func(_t): _submit_login())
	_calm(card)


func _build_work() -> void:
	work = VBoxContainer.new()
	work.add_theme_constant_override("separation", 8)
	work.visible = false
	add_child(work)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	work.add_child(header)
	var title := ThemeKit.label("REACH CHART", 22)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.clip_text = false
	title.custom_minimum_size = Vector2(168, 28)
	title.size_flags_horizontal = Control.SIZE_SHRINK_END
	header.add_child(title)
	who = ThemeKit.label("", 14, Color("d7e6c8"))
	who.autowrap_mode = TextServer.AUTOWRAP_OFF
	who.clip_text = true
	who.custom_minimum_size = Vector2(180, 24)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(who)
	for pair in [["environments", "Worlds"], ["resources", "Deposits"], ["npcs", "NPCs"], ["account", "Account"]]:
		var button := ThemeKit.button(pair[1])
		button.custom_minimum_size = Vector2(108, 34)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(_set_mode.bind(pair[0]))
		mode_buttons[pair[0]] = button
		header.add_child(button)
	var sign_out := ThemeKit.button("Sign out")
	sign_out.custom_minimum_size = Vector2(96, 34)
	sign_out.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sign_out.pressed.connect(_sign_out)
	header.add_child(sign_out)
	var back := ThemeKit.button("Back")
	back.custom_minimum_size = Vector2(72, 34)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): closed.emit())
	header.add_child(back)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	work.add_child(tools)
	for pair in [["Latch", "latch"], ["Nest", "nest"], ["Whole Reach", "reach"], ["Zoom in", "in"], ["Zoom out", "out"], ["Hide rocks", "rocks"], ["Near", "near"], ["Undo", "undo"]]:
		var tool := ThemeKit.button(pair[0])
		tool.custom_minimum_size = Vector2(96, 32)
		tool.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tool.pressed.connect(_map_tool.bind(pair[1]))
		tools.add_child(tool)
		if pair[1] == "rocks":
			rocks_button = tool
		elif pair[1] == "near":
			near_button = tool
		elif pair[1] == "undo":
			undo_button = tool
			undo_button.disabled = true
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	work.add_child(body)
	map = MapTiles.new()
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map.clip_contents = true
	map.picked.connect(_select)
	map.placed.connect(_place)
	body.add_child(map)
	side_panel = PanelContainer.new()
	side_panel.custom_minimum_size = Vector2(400, 0)
	side_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(side_panel)
	var scroll := ScrollContainer.new()
	side_scroll = scroll
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_panel.add_child(scroll)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(376, 0)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 6)
	scroll.add_child(side)
	search = _line("Search this list", false)
	search.text_changed.connect(func(_t): _fill())
	side.add_child(search)
	tally = ThemeKit.label("", 13, Color("b7ab96"))
	side.add_child(tally)
	var focus_row := HBoxContainer.new()
	focus_row.add_theme_constant_override("separation", 6)
	side.add_child(focus_row)
	for pair in [["all", "All"], ["chart", "Chart"], ["removed", "Removed"]]:
		var focus := ThemeKit.button(pair[1])
		focus.custom_minimum_size = Vector2(0, 30)
		focus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus.pressed.connect(_set_focus.bind(pair[0]))
		focus_buttons[pair[0]] = focus
		focus_row.add_child(focus)
	list = ItemList.new()
	list.custom_minimum_size = Vector2(0, 96)
	list.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	list.item_selected.connect(_on_list)
	side.add_child(list)
	side.add_child(ThemeKit.label("Inspector", 16, Color("f4ecdf")))
	name_edit = _line("Name", false)
	x_edit = _line("X", false)
	y_edit = _line("Y", false)
	x_edit.text = "0"
	y_edit.text = "0"
	radius_edit = _line("Radius in metres", false)
	radius_edit.text = "90"
	size_edit = _line("Size in metres", false)
	size_edit.text = "28"
	units_edit = _line("Units in the seam", false)
	units_edit.text = "3"
	kind_pick = OptionButton.new()
	style_pick = OptionButton.new()
	material_pick = OptionButton.new()
	class_pick = OptionButton.new()
	team_pick = OptionButton.new()
	for style in ReachLedger.STYLES:
		style_pick.add_item(style.capitalize())
		style_pick.set_item_metadata(style_pick.item_count - 1, style)
	var mats: Array = Game.defs.harvest.materials.keys()
	mats.sort()
	for mat in mats:
		material_pick.add_item(str(Game.defs.harvest.materials[mat].name))
		material_pick.set_item_metadata(material_pick.item_count - 1, mat)
	for id in Game.defs.ships:
		class_pick.add_item(str(Game.defs.ships[id].class_name))
		class_pick.set_item_metadata(class_pick.item_count - 1, id)
	for team in [["vellum_compact", "Vellum Compact"], ["red_keel", "Red Keel"], ["drift", "Drift"]]:
		team_pick.add_item(team[1])
		team_pick.set_item_metadata(team_pick.item_count - 1, team[0])
	style_pick.select(0)
	material_pick.select(0)
	class_pick.select(0)
	team_pick.select(0)
	moon_box = CheckButton.new()
	moon_box.text = "Moon"
	ring_box = CheckButton.new()
	ring_box.text = "Rings"
	kind_pick.item_selected.connect(func(_i): _sync_form())
	var sheet := HBoxContainer.new()
	sheet.add_theme_constant_override("separation", 8)
	side.add_child(sheet)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 4)
	right.add_theme_constant_override("separation", 4)
	sheet.add_child(left)
	sheet.add_child(right)
	field_boxes["sheet"] = sheet
	var coords := HBoxContainer.new()
	coords.add_theme_constant_override("separation", 6)
	coords.add_child(x_edit)
	coords.add_child(y_edit)
	var body_row := HBoxContainer.new()
	body_row.add_theme_constant_override("separation", 8)
	body_row.add_child(moon_box)
	body_row.add_child(ring_box)
	_stack(left, "Name", name_edit, "name")
	_stack(right, "Position", coords, "position")
	_stack(left, "Kind", kind_pick, "kind")
	_stack(right, "Radius", radius_edit, "radius")
	_stack(left, "Surface", style_pick, "style")
	_stack(right, "Body", body_row, "body")
	_stack(left, "Cargo", material_pick, "material")
	_stack(right, "Size", size_edit, "size")
	_stack(left, "Units", units_edit, "units")
	_stack(right, "Hull", class_pick, "class")
	_stack(left, "Faction", team_pick, "team")
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	side.add_child(actions)
	add_button = ThemeKit.button("Add here")
	add_button.pressed.connect(_add)
	apply_button = ThemeKit.button("Save changes")
	apply_button.pressed.connect(_apply_edit)
	actions.add_child(add_button)
	actions.add_child(apply_button)
	var second := HBoxContainer.new()
	second.add_theme_constant_override("separation", 6)
	side.add_child(second)
	remove_button = ThemeKit.button("Remove")
	remove_button.pressed.connect(_remove)
	copy_button = ThemeKit.button("Duplicate")
	copy_button.pressed.connect(_duplicate)
	restore_button = ThemeKit.button("Restore")
	restore_button.pressed.connect(_restore)
	second.add_child(remove_button)
	second.add_child(copy_button)
	second.add_child(restore_button)
	email_edit = _line("Email", false)
	current_edit = _line("Current password", true)
	next_edit = _line("New password, blank keeps the old one", true)
	confirm_edit = _line("Confirm new password", true)
	_stack(side, "Email", email_edit, "email")
	_stack(side, "Current password", current_edit, "current")
	_stack(side, "New password", next_edit, "next")
	_stack(side, "Confirm", confirm_edit, "confirm")
	account_button = ThemeKit.button("Save account")
	account_button.pressed.connect(_save_account)
	side.add_child(account_button)
	note = ThemeKit.label("Drag a selected dot to set X and Y. The pale ring is the unsaved edit. Save writes it. Drag empty dark to pan.", 13, Color("8ec4d4"))
	side.add_child(note)
	side.move_child(add_button.get_parent(), 2)
	side.move_child(remove_button.get_parent(), 3)
	x_edit.text_changed.connect(func(_t): _preview())
	y_edit.text_changed.connect(func(_t): _preview())
	radius_edit.text_changed.connect(func(_t): _preview())
	size_edit.text_changed.connect(func(_t): _preview())
	map.moved.connect(_on_drag)
	_set_mode("environments")


func _submit_login() -> void:
	var err := ReachLedger.sign_in(login_email.text, login_password.text)
	login_password.text = ""
	login_error.text = err
	if err == "":
		_on_show()


func _sign_out() -> void:
	ReachLedger.sign_out()
	selected = ""
	_on_show()


func _set_mode(next: String) -> void:
	mode = next
	selected = ""
	if kind_pick != null:
		kind_pick.clear()
		if mode == "environments":
			kind_pick.add_item("World")
			kind_pick.add_item("Region")
		elif mode == "resources":
			kind_pick.add_item("Ore rock")
			kind_pick.add_item("Torn plate")
			kind_pick.add_item("Abandoned hull")
		if kind_pick.item_count > 0:
			kind_pick.select(0)
	_sync_form()
	if work != null and work.visible:
		_fill()


func _sync_form() -> void:
	var editing := mode != "account"
	var world := mode == "environments" and kind_pick.selected == 0
	var region := mode == "environments" and kind_pick.selected == 1
	var deposit := mode == "resources"
	var hulk := deposit and kind_pick.selected == 2
	_show("sheet", editing)
	_show("name", editing)
	_show("position", editing)
	_show("kind", mode == "environments" or deposit)
	_show("radius", world or region)
	_show("style", world)
	_show("body", world)
	_show("material", deposit)
	_show("size", deposit)
	_show("units", deposit)
	_show("class", hulk or mode == "npcs")
	_show("team", mode == "npcs")
	search.visible = editing
	list.visible = editing
	if focus_buttons.has("all"):
		focus_buttons["all"].get_parent().visible = editing
	add_button.get_parent().visible = editing
	remove_button.get_parent().visible = editing
	_show("email", not editing)
	_show("current", not editing)
	_show("next", not editing)
	_show("confirm", not editing)
	account_button.visible = not editing
	for key in mode_buttons:
		mode_buttons[key].modulate = Color("f4ecdf") if key == mode else Color("8d8474")
	_sync_buttons()


func _show(key: String, on: bool) -> void:
	if field_boxes.has(key):
		field_boxes[key].visible = on


func _reload() -> void:
	who.text = ReachLedger.session
	_fill()


func _fill() -> void:
	if list == null:
		return
	filling = true
	list.clear()
	var view: Dictionary = ReachLedger.rows(Game.defs)
	map.marks = []
	map.pocket = view.pocket
	map.nest = view.nest
	map.slat = float(view.slat)
	map.selected = selected
	var pool: Array = view[mode] if view.has(mode) else []
	for group in ["environments", "resources", "npcs"]:
		for row in view[group]:
			map.marks.append(row)
	var picked: Dictionary = ReachLedger.pick_list(pool, search.text, 28, list_focus)
	for key in focus_buttons:
		focus_buttons[key].modulate = Color("f4ecdf") if key == list_focus else Color("8d8474")
	tally.text = "Showing %d of %d." % [picked.rows.size(), int(picked.total)]
	if picked.rows.size() < int(picked.total):
		tally.text += " Search finds the rest."
	for row in picked.rows:
		var title := str(row.name)
		if row.removed:
			title = "removed · " + title
		elif row.edited:
			title = "edited · " + title
		elif row.chart:
			title = "chart · " + title
		list.add_item("%s  %s" % [title, row.detail])
		list.set_item_metadata(list.item_count - 1, row.id)
		if str(row.id) == selected:
			list.select(list.item_count - 1)
	_focus_map()
	map.queue_redraw()
	filling = false
	_sync_buttons()


func _on_list(index: int) -> void:
	if filling:
		return
	_select(str(list.get_item_metadata(index)))


func _select(id: String) -> void:
	selected = id
	map.selected = id
	var row := _selected_row()
	if not row.is_empty():
		map.center = row.pos
		map.span = minf(map.span, 1800.0)
		_load_row(row)
	_focus_map()
	map.queue_redraw()
	for i in list.item_count:
		if str(list.get_item_metadata(i)) == id and not list.is_selected(i):
			filling = true
			list.select(i)
			filling = false
	_sync_buttons()


func _set_focus(next: String) -> void:
	list_focus = next
	_fill()


func _preview() -> void:
	if map == null or not _coords_typed():
		return
	map.preview = _aim(Vector2.ZERO)
	map.preview_on = true
	var metres := radius_edit.text if mode == "environments" else size_edit.text
	map.preview_radius = _typed(metres, 90.0 if mode == "environments" else 28.0)
	map.queue_redraw()
	if apply_button != null:
		apply_button.text = "Save *" if _dirty() else "Save changes"


func _dirty() -> bool:
	var row := _selected_row()
	if row.is_empty() or bool(row.get("removed", false)):
		return false
	if name_edit.text.strip_edges() != str(row.name):
		return true
	if _coords_typed() and _aim(row.pos).distance_to(row.pos) > 1.0:
		return true
	if mode == "environments" and absf(_typed(radius_edit.text, float(row.radius)) - float(row.radius)) > 0.5:
		return true
	if mode == "resources" and absf(_typed(size_edit.text, float(row.get("size", row.radius))) - float(row.get("size", row.radius))) > 0.5:
		return true
	return false


func _focus_map() -> void:
	if map == null:
		return
	var row := _selected_row()
	if row.is_empty():
		map.focus_reach = 0.0
		return
	map.focus = row.pos
	map.focus_reach = maxf(320.0, float(row.get("radius", 80.0)) * 3.0)


func _on_drag(pos: Vector2) -> void:
	x_edit.text = str(int(pos.x))
	y_edit.text = str(int(pos.y))
	_preview()


func _place(pos: Vector2) -> void:
	x_edit.text = str(int(pos.x))
	y_edit.text = str(int(pos.y))
	note.text = "Mark at %d, %d. Add here writes a new mark. Save changes moves the selected one." % [int(pos.x), int(pos.y)]
	_sync_buttons()


func _sync_buttons() -> void:
	if add_button == null:
		return
	add_button.disabled = mode == "account" or not _coords_typed()
	var row := _selected_row()
	var live := not row.is_empty() and not bool(row.get("removed", false))
	apply_button.disabled = not live
	apply_button.text = "Save *" if _dirty() else "Save changes"
	copy_button.disabled = not live
	undo_button.disabled = not has_undo
	kind_pick.disabled = live
	remove_button.disabled = row.is_empty() or bool(row.get("removed", false))
	restore_button.disabled = row.is_empty() or not bool(row.get("removed", false))


func _selected_row() -> Dictionary:
	if selected == "" or mode == "account":
		return {}
	var view: Dictionary = ReachLedger.rows(Game.defs)
	for row in view[mode]:
		if str(row.id) == selected:
			return row
	return {}


func _add() -> void:
	var called := name_edit.text.strip_edges()
	if called == "":
		_say("Name the mark first.")
		return
	if not _coords_typed():
		_say("Type an X and a Y, or click the map.")
		return
	var doc := ReachLedger.chart(Game.defs)
	var entry := _entry(called, _aim(map.place))
	entry.id = _fresh()
	if mode == "environments":
		entry.kind = "region" if kind_pick.selected == 1 else "world"
	elif mode == "resources":
		entry.kind = ["meteor", "wreckage", "derelict"][clampi(kind_pick.selected, 0, 2)]
	doc[mode].add.append(entry)
	map.has_place = false
	_commit(doc, "Added %s." % called)


func _apply_edit() -> void:
	var row := _selected_row()
	if row.is_empty() or bool(row.removed):
		_say("Select a live mark first.")
		return
	var called := name_edit.text.strip_edges()
	if called == "":
		_say("The mark needs a name.")
		return
	var at := _aim(row.pos)
	var doc := ReachLedger.chart(Game.defs)
	var entry := _entry(called, at)
	entry.id = selected
	if row.kind == "region" or row.kind == "world":
		entry.kind = str(row.kind)
	elif mode == "resources":
		entry.kind = str(row.kind)
	if row.chart:
		var kept: Array = []
		for old in doc[mode].add:
			if str(old.id) != selected:
				kept.append(old)
		kept.append(entry)
		doc[mode].add = kept
	else:
		entry.erase("id")
		doc[mode].edits[selected] = entry
	map.has_place = false
	_commit(doc, "Saved %s." % called)


func _remove() -> void:
	var row := _selected_row()
	if row.is_empty() or row.removed:
		return
	var doc := ReachLedger.chart(Game.defs)
	if row.chart:
		var kept: Array = []
		for entry in doc[mode].add:
			if str(entry.id) != selected:
				kept.append(entry)
		doc[mode].add = kept
	elif selected not in doc[mode].remove:
		doc[mode].remove.append(selected)
	_commit(doc, "Removed %s." % row.name)


func _restore() -> void:
	var row := _selected_row()
	if row.is_empty() or not row.removed:
		return
	var doc := ReachLedger.chart(Game.defs)
	var kept: Array = []
	for id in doc[mode].remove:
		if str(id) != selected:
			kept.append(id)
	doc[mode].remove = kept
	_commit(doc, "Restored %s." % row.name)


func _duplicate() -> void:
	var row := _selected_row()
	if row.is_empty() or bool(row.removed):
		_say("Select a live mark first.")
		return
	var called := name_edit.text.strip_edges()
	if called == "":
		called = str(row.name)
	var doc := ReachLedger.chart(Game.defs)
	var entry := _entry("%s copy" % called, _aim(row.pos) + Vector2(180, 140))
	entry.id = _fresh()
	if mode == "environments" or mode == "resources":
		entry.kind = str(row.kind)
	doc[mode].add.append(entry)
	_commit(doc, "Duplicated %s." % called)


func _undo() -> void:
	if not has_undo:
		return
	var err := ReachLedger.commit(Game.defs, undo_doc)
	has_undo = false
	undo_button.disabled = true
	if err != "":
		_say(err)
		return
	_say("Undid the last chart edit.")
	_fill()
	changed.emit()


func _commit(doc: Dictionary, done: String) -> void:
	var prior: Dictionary = ReachLedger.chart(Game.defs).duplicate(true)
	var err := ReachLedger.commit(Game.defs, doc)
	if err != "":
		_say(err)
		return
	undo_doc = prior
	has_undo = true
	undo_button.disabled = false
	_say(done)
	_fill()
	changed.emit()


func _save_account() -> void:
	if next_edit.text != "" and next_edit.text != confirm_edit.text:
		_say("The new password does not match.")
		return
	var err := ReachLedger.change_account(current_edit.text, email_edit.text, next_edit.text)
	current_edit.text = ""
	next_edit.text = ""
	confirm_edit.text = ""
	if err != "":
		_say(err)
		return
	who.text = ReachLedger.session
	email_edit.text = ReachLedger.session
	_say("Account saved on this machine.")


func _coords_typed() -> bool:
	return x_edit.text.is_valid_float() and y_edit.text.is_valid_float()


func _aim(fallback: Vector2) -> Vector2:
	if not _coords_typed():
		return fallback
	return Vector2(clampf(float(x_edit.text), -12000.0, 12000.0), clampf(float(y_edit.text), -12000.0, 12000.0))


func _entry(called: String, at: Vector2) -> Dictionary:
	var entry := {"name": called, "x": at.x, "y": at.y}
	if mode == "environments":
		entry.radius = _typed(radius_edit.text, 360.0 if kind_pick.selected == 1 else 90.0)
		entry.style = str(style_pick.get_item_metadata(style_pick.selected))
		entry.moon = moon_box.button_pressed
		entry.ring = ring_box.button_pressed
	elif mode == "resources":
		entry.material = str(material_pick.get_item_metadata(material_pick.selected))
		entry.size = _typed(size_edit.text, 28.0)
		entry.units = int(_typed(units_edit.text, 3.0))
		entry.class_id = str(class_pick.get_item_metadata(class_pick.selected))
	else:
		entry.class_id = str(class_pick.get_item_metadata(class_pick.selected))
		entry.team = str(team_pick.get_item_metadata(team_pick.selected))
	return entry


func _load_row(row: Dictionary) -> void:
	name_edit.text = str(row.name)
	x_edit.text = str(int(row.pos.x))
	y_edit.text = str(int(row.pos.y))
	if mode == "environments":
		kind_pick.select(1 if str(row.kind) == "region" else 0)
		radius_edit.text = str(int(row.radius))
		_choose(style_pick, str(row.style))
		moon_box.button_pressed = bool(row.moon)
		ring_box.button_pressed = bool(row.ring)
	elif mode == "resources":
		var kinds := ["meteor", "wreckage", "derelict"]
		kind_pick.select(maxi(kinds.find(str(row.kind)), 0))
		_choose(material_pick, str(row.material) if str(row.material) != "" else str(row.style))
		size_edit.text = str(int(row.get("size", row.radius)))
		units_edit.text = str(maxi(int(row.units), 1))
		_choose(class_pick, str(row.class_id) if str(row.class_id) != "" else str(row.team))
	else:
		_choose(class_pick, str(row.class_id) if str(row.class_id) != "" else str(row.style))
		_choose(team_pick, str(row.team) if str(row.team) != "" else str(row.kind))


func _choose(option: OptionButton, value: String) -> void:
	for i in option.item_count:
		if str(option.get_item_metadata(i)) == value:
			option.select(i)
			return


func _map_tool(which: String) -> void:
	if which == "latch":
		map.jump(map.pocket, 1600.0)
	elif which == "nest":
		map.jump(map.nest, 1600.0)
	elif which == "reach":
		map.jump(Vector2.ZERO, 52000.0)
	elif which == "in":
		map.zoom_about(0.8)
	elif which == "out":
		map.zoom_about(1.25)
	elif which == "rocks":
		map.show_resources = not map.show_resources
		rocks_button.text = "Show rocks" if not map.show_resources else "Hide rocks"
		map.queue_redraw()
		_say("Rocks are on the map." if map.show_resources else "Rocks are hidden. Worlds and ships stay.")
	elif which == "near":
		map.near_only = not map.near_only
		near_button.text = "Near" if map.near_only else "All marks"
		map.queue_redraw()
		_say("Deposits stay near the selection." if map.near_only else "Every deposit in view is drawn.")
	elif which == "undo":
		_undo()


func _stack(side: Node, title: String, field: Control, key: String) -> void:
	var box := _labeled(title, field)
	field_boxes[key] = box
	side.add_child(box)


func _fresh() -> String:
	var prefix := "chart_npc_"
	if mode == "environments":
		prefix = "chart_region_" if kind_pick.selected == 1 else "chart_world_"
	elif mode == "resources":
		prefix = "chart_node_"
	var used := {}
	var view: Dictionary = ReachLedger.rows(Game.defs)
	for group in view:
		if typeof(view[group]) != TYPE_ARRAY:
			continue
		for row in view[group]:
			used[str(row.id)] = true
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for _i in 24:
		var id := prefix + "%06x" % (rng.randi() & 0xffffff)
		if not used.has(id):
			return id
	return prefix + "extra"


func _say(text: String) -> void:
	note.text = text


func _typed(text: String, fallback: float) -> float:
	if not text.is_valid_float():
		return fallback
	return float(text)


func _line(hint: String, secret: bool) -> LineEdit:
	var node := LineEdit.new()
	node.placeholder_text = hint
	node.secret = secret
	node.custom_minimum_size = Vector2(0, 32)
	node.add_theme_color_override("font_color", Color("e7f7ff"))
	return node


func _calm(node: Node) -> void:
	if node is Label:
		var label := node as Label
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_text = true
		label.custom_minimum_size = Vector2(400, 26)
	for child in node.get_children():
		_calm(child)


func _labeled(title: String, field: Control) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_child(ThemeKit.label(title, 13, Color("5ad7f0")))
	box.add_child(field)
	return box


class MapTiles extends Control:
	signal picked(id: String)
	signal placed(pos: Vector2)
	signal moved(pos: Vector2)
	var marks: Array = []
	var pocket := Vector2.ZERO
	var nest := Vector2.ZERO
	var slat := 14720.0
	var selected := ""
	var center := Vector2.ZERO
	var span := 52000.0
	var place := Vector2.ZERO
	var has_place := false
	var show_resources := true
	var near_only := true
	var focus := Vector2.ZERO
	var focus_reach := 0.0
	var preview := Vector2.ZERO
	var preview_radius := 90.0
	var preview_on := false
	var _drag := false
	var _moving := false
	var _press := Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_zoom(event.position, 0.85)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_zoom(event.position, 1.18)
			elif event.button_index == MOUSE_BUTTON_LEFT:
				_press = event.position
				if _hit(event.position) == selected and selected != "":
					_moving = true
				else:
					_drag = true
		elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var dragged: bool = _moving
			_drag = false
			_moving = false
			if dragged:
				moved.emit(_world(event.position))
			elif event.position.distance_to(_press) <= 5.0:
				_click(event.position)
		elif event is InputEventMouseMotion and _moving and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			preview = _world(event.position)
			preview_on = true
			moved.emit(preview)
			queue_redraw()
		elif event is InputEventMouseMotion and _drag and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			var scale := span / maxf(1.0, minf(size.x, size.y))
			center -= event.relative * scale
			queue_redraw()
		else:
			return
		accept_event()

	func _drawn(row: Dictionary) -> bool:
		if str(row.group) != "resources":
			return true
		if not show_resources:
			return false
		var keep := str(row.id) == selected or bool(row.get("chart", false)) or bool(row.get("edited", false))
		if span > 2600.0 and not keep:
			return false
		if near_only and focus_reach > 0.0 and not keep and row.pos.distance_to(focus) > focus_reach:
			return false
		return true

	func _hit(screen: Vector2) -> String:
		var best := ""
		var score := 16.0
		for row in marks:
			if not _drawn(row):
				continue
			var dist: float = screen.distance_to(_screen(row.pos))
			if dist < score:
				score = dist
				best = str(row.id)
		return best

	func _click(screen: Vector2) -> void:
		var best := _hit(screen)
		if best != "":
			picked.emit(best)
			return
		place = _world(screen)
		has_place = true
		placed.emit(place)
		queue_redraw()

	func _zoom(screen: Vector2, factor: float) -> void:
		var before := _world(screen)
		span = clampf(span * factor, 700.0, 96000.0)
		var after := _world(screen)
		center += before - after
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("070913"))
		var origin: Vector2 = _world(Vector2.ZERO)
		var corner: Vector2 = _world(size)
		var step := 500.0
		var x0: float = floor(minf(origin.x, corner.x) / step) * step
		var x1: float = maxf(origin.x, corner.x)
		var y0: float = floor(minf(origin.y, corner.y) / step) * step
		var y1: float = maxf(origin.y, corner.y)
		var x: float = x0
		while x < x1:
			var y: float = y0
			while y < y1:
				var a := _screen(Vector2(x, y))
				var b := _screen(Vector2(x + step, y + step))
				var tile := Color("10182a")
				var dist := Vector2(x + step * 0.5, y + step * 0.5).length()
				if dist < 700.0:
					tile = Color("3a2a16")
				elif absf(dist - slat) < 420.0:
					tile = Color("2c2416")
				elif dist > 5000.0:
					tile = Color("0c1220")
				if (int(x / step) + int(y / step)) % 2 == 0:
					tile = tile.lightened(0.06)
				draw_rect(Rect2(a, b - a), tile)
				y += step
			x += step
		draw_arc(_screen(Vector2.ZERO), _pixels(slat), 0, TAU, 96, Color("c4923a88"), 1.4, true)
		draw_circle(_screen(Vector2.ZERO), 5.0, Color("ffca7e"))
		draw_rect(Rect2(_screen(pocket) - Vector2(4, 4), Vector2(8, 8)), Color("d7e6c8"))
		draw_circle(_screen(nest), 4.0, Color("ff8770"))
		for row in marks:
			if not _drawn(row):
				continue
			var keep := str(row.id) == selected or bool(row.get("chart", false)) or bool(row.get("edited", false))
			var at: Vector2 = _screen(row.pos)
			if str(row.group) == "environments" and (str(row.kind) == "region" or str(row.id) == selected):
				var ring := Color("8aa896") if str(row.kind) == "region" else Color("f0c27a")
				draw_arc(at, maxf(6.0, _pixels(float(row.radius))), 0, TAU, 48, ring, 1.3, true)
			var col := Color("f0c27a")
			if str(row.group) == "resources":
				col = Color("d2652e")
			elif str(row.group) == "npcs":
				col = Color("9ecbff") if str(row.kind) == "vellum_compact" else Color("ff8770")
			elif str(row.kind) == "region":
				col = Color("8aa896")
			if row.removed:
				col.a = 0.35
			var radius := 11.0 if str(row.id) == selected or str(row.group) == "environments" else 5.0
			draw_circle(at, radius, col)
			var label_it := str(row.id) == selected
			if str(row.group) == "resources":
				label_it = label_it or (span < 1100.0 and keep)
			elif span < 2800.0:
				label_it = true
			if label_it:
				draw_string(ThemeDB.fallback_font, at + Vector2(8, -8), str(row.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("e7f7ff"))
		if preview_on:
			var ghost := _screen(preview)
			draw_arc(ghost, maxf(8.0, _pixels(preview_radius)), 0, TAU, 48, Color("f4ecdf"), 1.6, true)
			draw_line(ghost - Vector2(8, 0), ghost + Vector2(8, 0), Color("f4ecdf"), 1.4)
			draw_line(ghost - Vector2(0, 8), ghost + Vector2(0, 8), Color("f4ecdf"), 1.4)
		if has_place:
			var at := _screen(place)
			draw_line(at - Vector2(8, 0), at + Vector2(8, 0), Color("f4ecdf"), 1.4)
			draw_line(at - Vector2(0, 8), at + Vector2(0, 8), Color("f4ecdf"), 1.4)
		var legend := "Gold world   Green ring is a region   Rust deposit   Blue patrol   Green square is the Latch"
		draw_string(ThemeDB.fallback_font, Vector2(12, size.y - 16), legend, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("8ec4d4"))

	func jump(at: Vector2, next_span: float) -> void:
		center = at
		span = clampf(next_span, 700.0, 96000.0)
		queue_redraw()

	func zoom_about(factor: float) -> void:
		span = clampf(span * factor, 700.0, 96000.0)
		queue_redraw()

	func _screen(world: Vector2) -> Vector2:
		var scale := minf(size.x, size.y) / span
		return size * 0.5 + (world - center) * scale

	func _world(screen: Vector2) -> Vector2:
		var scale := span / maxf(1.0, minf(size.x, size.y))
		return center + (screen - size * 0.5) * scale

	func _pixels(metres: float) -> float:
		return metres * minf(size.x, size.y) / span
