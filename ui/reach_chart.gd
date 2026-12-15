extends Control

## Guild chart. Signed-in edits add and remove worlds, deposits and NPCs on a tiled map of the Reach.
signal changed
signal closed

var gate: Control
var work: Control
var map
var list: ItemList
var note: Label
var who: Label
var search: LineEdit
var name_edit: LineEdit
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
var remove_button: Button
var restore_button: Button
var save_button: Button
var mode := "environments"
var selected := ""
var filling := false
var login_email: LineEdit
var login_password: LineEdit
var login_error: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = ThemeKit.build()
	_build_gate()
	_build_work()
	resized.connect(_fit)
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
	work = HBoxContainer.new()
	work.add_theme_constant_override("separation", 12)
	work.visible = false
	add_child(work)
	map = MapTiles.new()
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map.picked.connect(_select)
	map.placed.connect(_place)
	work.add_child(map)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(360, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	work.add_child(scroll)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 6)
	scroll.add_child(side)
	who = ThemeKit.label("", 13, Color("d7e6c8"))
	side.add_child(who)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 4)
	side.add_child(modes)
	for pair in [["environments", "Worlds"], ["resources", "Deposits"], ["npcs", "NPCs"], ["account", "Account"]]:
		var button := ThemeKit.button(pair[1])
		button.pressed.connect(_set_mode.bind(pair[0]))
		modes.add_child(button)
	search = _line("Search marks", false)
	search.text_changed.connect(func(_t): _fill())
	side.add_child(search)
	list = ItemList.new()
	list.custom_minimum_size = Vector2(0, 180)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.item_selected.connect(_on_list)
	side.add_child(list)
	name_edit = _line("Name", false)
	radius_edit = _line("Radius, metres", false)
	radius_edit.text = "90"
	size_edit = _line("Size, metres", false)
	size_edit.text = "28"
	units_edit = _line("Units", false)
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
	for node in [name_edit, radius_edit, size_edit, units_edit, kind_pick, style_pick, material_pick, class_pick, team_pick, moon_box, ring_box]:
		side.add_child(node)
	add_button = ThemeKit.button("Add at the mark")
	add_button.pressed.connect(_add)
	remove_button = ThemeKit.button("Remove")
	remove_button.pressed.connect(_remove)
	restore_button = ThemeKit.button("Restore")
	restore_button.pressed.connect(_restore)
	side.add_child(add_button)
	side.add_child(remove_button)
	side.add_child(restore_button)
	email_edit = _line("New email", false)
	current_edit = _line("Current password", true)
	next_edit = _line("New password", true)
	confirm_edit = _line("Confirm new password", true)
	for node in [email_edit, current_edit, next_edit, confirm_edit]:
		side.add_child(node)
	save_button = ThemeKit.button("Save account")
	save_button.pressed.connect(_save_account)
	side.add_child(save_button)
	note = ThemeKit.label("Click a tile to mark a spot. Wheel zooms. Drag pans.", 13, Color("cbb892"))
	side.add_child(note)
	var sign_out := ThemeKit.button("Sign out")
	sign_out.pressed.connect(_sign_out)
	side.add_child(sign_out)
	var back := ThemeKit.button("Back")
	back.pressed.connect(func(): closed.emit())
	side.add_child(back)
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
	name_edit.visible = editing
	kind_pick.visible = mode == "environments" or deposit
	radius_edit.visible = world or region
	style_pick.visible = world
	moon_box.visible = world
	ring_box.visible = world
	material_pick.visible = deposit
	size_edit.visible = deposit
	units_edit.visible = deposit
	class_pick.visible = hulk or mode == "npcs"
	team_pick.visible = mode == "npcs"
	add_button.visible = editing
	remove_button.visible = editing
	restore_button.visible = editing
	search.visible = editing
	list.visible = editing
	for node in [email_edit, current_edit, next_edit, confirm_edit, save_button]:
		node.visible = not editing
	_sync_buttons()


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
	var query := search.text.strip_edges().to_lower()
	for group in ["environments", "resources", "npcs"]:
		for row in view[group]:
			map.marks.append(row)
			if group != mode:
				continue
			var blob := ("%s %s %s" % [row.name, row.id, row.detail]).to_lower()
			if query != "" and blob.find(query) < 0:
				continue
			var title := str(row.name)
			if row.removed:
				title = "removed · " + title
			elif row.chart:
				title = "chart · " + title
			list.add_item("%s  %s" % [title, row.detail])
			list.set_item_metadata(list.item_count - 1, row.id)
			if str(row.id) == selected:
				list.select(list.item_count - 1)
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
	map.queue_redraw()
	for i in list.item_count:
		if str(list.get_item_metadata(i)) == id and not list.is_selected(i):
			filling = true
			list.select(i)
			filling = false
	_sync_buttons()


func _place(pos: Vector2) -> void:
	note.text = "Mark at %d, %d. Add writes it onto the chart." % [int(pos.x), int(pos.y)]
	_sync_buttons()


func _sync_buttons() -> void:
	if add_button == null:
		return
	add_button.disabled = not map.has_place or mode == "account"
	var row := _selected_row()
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
	if not map.has_place:
		_say("Click a tile first.")
		return
	var called := name_edit.text.strip_edges()
	if called == "":
		_say("Name the mark first.")
		return
	var doc := ReachLedger.chart(Game.defs)
	var entry := {"id": _fresh(), "name": called, "x": map.place.x, "y": map.place.y}
	if mode == "environments":
		entry.kind = "region" if kind_pick.selected == 1 else "world"
		entry.radius = _typed(radius_edit.text, 360.0 if entry.kind == "region" else 90.0)
		entry.style = str(style_pick.get_item_metadata(style_pick.selected))
		entry.moon = moon_box.button_pressed
		entry.ring = ring_box.button_pressed
	elif mode == "resources":
		entry.kind = ["meteor", "wreckage", "derelict"][clampi(kind_pick.selected, 0, 2)]
		entry.material = str(material_pick.get_item_metadata(material_pick.selected))
		entry.size = _typed(size_edit.text, 28.0)
		entry.units = int(_typed(units_edit.text, 3.0))
		entry.class_id = str(class_pick.get_item_metadata(class_pick.selected))
	else:
		entry.class_id = str(class_pick.get_item_metadata(class_pick.selected))
		entry.team = str(team_pick.get_item_metadata(team_pick.selected))
	doc[mode].add.append(entry)
	_commit(doc, "Added %s." % called)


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


func _commit(doc: Dictionary, done: String) -> void:
	var err := ReachLedger.commit(Game.defs, doc)
	if err != "":
		_say(err)
		return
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
	node.add_theme_color_override("font_color", Color("e6d7bf"))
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
	box.add_child(ThemeKit.label(title, 13, Color("8a7344")))
	box.add_child(field)
	return box


class MapTiles extends Control:
	signal picked(id: String)
	signal placed(pos: Vector2)
	var marks: Array = []
	var pocket := Vector2.ZERO
	var nest := Vector2.ZERO
	var slat := 3680.0
	var selected := ""
	var center := Vector2.ZERO
	var span := 10400.0
	var place := Vector2.ZERO
	var has_place := false
	var _drag := false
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
				_drag = true
				_press = event.position
		elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_drag = false
			if event.position.distance_to(_press) <= 5.0:
				_click(event.position)
		elif event is InputEventMouseMotion and _drag and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			var scale := span / maxf(1.0, minf(size.x, size.y))
			center -= event.relative * scale
			queue_redraw()
		else:
			return
		accept_event()

	func _click(screen: Vector2) -> void:
		var best := ""
		var score := 16.0
		for row in marks:
			var dist: float = screen.distance_to(_screen(row.pos))
			if dist < score:
				score = dist
				best = str(row.id)
		if best != "":
			picked.emit(best)
			return
		place = _world(screen)
		has_place = true
		placed.emit(place)
		queue_redraw()

	func _zoom(screen: Vector2, factor: float) -> void:
		var before := _world(screen)
		span = clampf(span * factor, 700.0, 16000.0)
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
			if str(row.group) == "resources" and span > 2000.0 and str(row.id) != selected:
				continue
			var at: Vector2 = _screen(row.pos)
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
			if str(row.id) == selected or span < 2800.0:
				draw_string(ThemeDB.fallback_font, at + Vector2(8, -8), str(row.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("e6d7bf"))
		if has_place:
			var at := _screen(place)
			draw_line(at - Vector2(8, 0), at + Vector2(8, 0), Color("f4ecdf"), 1.4)
			draw_line(at - Vector2(0, 8), at + Vector2(0, 8), Color("f4ecdf"), 1.4)

	func _screen(world: Vector2) -> Vector2:
		var scale := minf(size.x, size.y) / span
		return size * 0.5 + (world - center) * scale

	func _world(screen: Vector2) -> Vector2:
		var scale := span / maxf(1.0, minf(size.x, size.y))
		return center + (screen - size * 0.5) * scale

	func _pixels(metres: float) -> float:
		return metres * minf(size.x, size.y) / span
