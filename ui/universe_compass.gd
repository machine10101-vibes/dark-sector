extends Control

signal dismissed
signal approach(id: String, pin: Vector2)
signal navigate(mark: Dictionary)
const Catalog := preload("res://ui/compass_catalog.gd")
const PAGE_SIZE := 32
var chart := preload("res://ui/compass_map.gd").new()
var catalog: Catalog
var ledger := Panel.new()
var search := LineEdit.new()
var scroll := ScrollContainer.new()
var rows := VBoxContainer.new()
var heading := Label.new()
var back := ThemeKit.button("Return to ship")
var tabs: Array[Button] = []
var tools: Array[Button] = []
var tab := 0
var page := 0
var unit := 1.
var touch := false
var full_map := false
var expand := ThemeKit.button("Map only")
var layers := ThemeKit.button("Layers")
var layer_panel := PanelContainer.new()
var switches: Array[Button] = []
var cluster := []
var cluster_page := 0
var action: Button
var preview: Button
var scroll_memory := 0
var source_tab := 0
var source_page := 0
var source_query := ""
var source_cluster := []
var source_cluster_page := 0


func open(sim: SectorSim, stage) -> void:
	theme = ThemeKit.build()
	catalog = Catalog.new(sim)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(chart)
	chart.picked.connect(_inspect)
	chart.crowded.connect(_crowd)
	chart.touched.connect(layer_panel.hide)
	chart.start(catalog, stage)
	add_child(heading)
	heading.add_theme_font_override("font", ThemeKit.DISPLAY)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.clip_text = true
	add_child(back)
	back.pressed.connect(dismissed.emit)
	add_child(expand)
	expand.pressed.connect(_toggle_index)
	add_child(layers)
	layers.pressed.connect(func(): layer_panel.visible = not layer_panel.visible)
	add_child(ledger)
	ledger.add_theme_stylebox_override("panel", ThemeKit.slot(Catalog.CYAN))
	ledger.add_child(search)
	search.placeholder_text = "Find by name or material"
	search.clear_button_enabled = true
	search.add_theme_font_override("font", ThemeKit.CONSOLE)
	search.text_changed.connect(func(_value): _browse(tab, 0, true))
	ledger.add_child(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(rows)
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	for i in Catalog.TABS.size():
		var button := ThemeKit.button(Catalog.TABS[i])
		button.pressed.connect(_browse.bind(i))
		ledger.add_child(button)
		tabs.append(button)
	_tool("Overview", _overview)
	_tool("My ship", _inspect.bind(catalog.ship))
	_tool("Pan", _toggle_pan)
	_tool("−", chart.zoom.bind(1.35))
	_tool("+", chart.zoom.bind(1. / 1.35))
	layer_panel.add_theme_stylebox_override("panel", ThemeKit.slot(Catalog.CYAN))
	var stack := VBoxContainer.new()
	layer_panel.add_child(stack)
	for label in ["Places", "Fleet", "Salvage", "Names", "Orbital paths"]:
		var button := ThemeKit.button("")
		button.toggle_mode = true
		button.button_pressed = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggled.connect(_layer.bind(switches.size(), button, label))
		stack.add_child(button)
		switches.append(button)
		_layer(true, switches.size() - 1, button, label)
	add_child(layer_panel)
	layer_panel.hide()
	resized.connect(_fit)
	_fit()


func _layer(on: bool, index: int, button: Button, label: String) -> void:
	button.text = ("●   " if on else "○   ") + label
	button.add_theme_color_override("font_color", Catalog.CYAN if on else Color("93a9bf"))
	if index < 3:
		chart.show_markers[index + 1] = on
	elif index == 3:
		chart.show_names = on
	else:
		chart.show_orbits = on
		chart.dirty = true
	if index == 2 and not on and chart.filtering and tab == 3:
		search.text = ""
		_browse(3)
	chart.queue_redraw()


func _toggle_index() -> void:
	full_map = not full_map
	expand.text = "Index" if full_map else "Map only"
	ledger.visible = not full_map
	layer_panel.hide()
	if full_map:
		search.release_focus()
	_fit()


func _tool(title: String, action: Callable) -> void:
	var button := ThemeKit.button(title)
	button.pressed.connect(action)
	tools.append(button)
	add_child(button)


func _toggle_pan() -> void:
	if chart.inspecting():
		chart.planet.toggle_distance()
		return
	chart.pan_mode = not chart.pan_mode
	tools[2].text = "Rotate" if chart.pan_mode else "Pan"
	chart.mouse_default_cursor_shape = CURSOR_DRAG if chart.pan_mode else CURSOR_CROSS
	queue_redraw()


func _fit() -> void:
	if size.x < 1. or size.y < 1.:
		return
	touch = ScreenKit.wants_touch()
	var tall := size.y > size.x
	unit = clampf(ScreenKit.view_per_window(), 1., minf(size.x / (470. if tall else 835.), size.y / 390.)) if touch else 1.
	var pad := 12. * unit
	var bar := (40. if touch and not tall else 46.) * unit
	var top := bar + pad * 2.
	var width := size.x if tall else maxf(350. * unit, minf(size.x * .29, 436. * unit))
	ledger.size = Vector2(width, size.y * .40 if tall else size.y - top)
	ledger.position = size - ledger.size
	chart.position = Vector2(0., top)
	chart.size = Vector2(size.x if tall or full_map else size.x - width, (ledger.position.y if tall and not full_map else size.y) - top * 2.)
	chart.fit(unit)
	heading.position = Vector2(pad * 1.5, pad)
	var short := size.x < 730. * unit
	heading.text = str(catalog.sim.defs.system.name).to_upper() + ("" if short else "   /   UNIVERSE")
	heading.size = Vector2(size.x - (302. if short else 400.) * unit, bar)
	heading.add_theme_font_size_override("font_size", roundi((14 if short else 19) * unit))
	var right := size.x
	back.text = "Return" if short else "Return to ship"
	for button in [back, expand, layers]:
		var w := (88. if short else 151. if button == back else 104.) * unit
		right -= w + 6. * unit
		_place(button, Vector2(right, pad), Vector2(w, bar), 15 if short else 17)
	for button in switches:
		button.custom_minimum_size = Vector2(175., 39.) * unit
		button.add_theme_font_size_override("font_size", roundi(17. * unit))
	layer_panel.reset_size()
	layer_panel.position = Vector2(right, top + 3.)
	for i in tabs.size():
		var w := (width - 2. * pad) / tabs.size()
		_place(tabs[i], Vector2(pad + i * w, pad), Vector2(w - 2., bar), 16)
	search.position = Vector2(pad, top)
	search.add_theme_font_size_override("font_size", roundi(18. * unit))
	search.size = Vector2(width - 2. * pad, bar)
	rows.add_theme_constant_override("separation", roundi(9. * unit))
	var x := pad
	for i in tools.size():
		var w := float([102, 91, 88, 55, 55][i]) * unit
		_place(tools[i], Vector2(x, chart.get_rect().end.y + pad), Vector2(w, bar), 22 if i > 2 else 17)
		x += w + 5. * unit
	_populate()
	queue_redraw()


func _place(button: Button, at: Vector2, box: Vector2, pixels := 17) -> void:
	button.add_theme_font_size_override("font_size", roundi(pixels * unit))
	button.position = at
	button.size = box


func _process(_delta: float) -> void:
	var caption := "Rotate" if chart.pan_mode else "Pan"
	if chart.inspecting():
		caption = "Globe" if chart.planet.span <= chart.PlanetView.NEAR else "Terrain"
	if tools.size()>2 and tools[2].text != caption:
		tools[2].text = caption
		queue_redraw()


func _draw() -> void:
	if catalog == null:
		return
	draw_rect(Rect2(0, 0, size.x, chart.position.y), Color("04101dfb"))
	var bottom := chart.get_rect().end.y
	draw_rect(Rect2(0, bottom, chart.size.x, chart.position.y), Color("04101dfb"))
	if chart.size.x > 768. * unit:
		var hint := "Drag to orbit   /   Right-drag to pan   /   Wheel to zoom"
		if chart.inspecting():
			hint = "Drag to explore   /   Tap to center   /   Pinch or scroll to zoom"
		elif touch:
			hint = "Pinch to zoom   /   Two fingers to pan"
		elif chart.pan_mode:
			hint = "Drag to pan   /   Wheel to zoom"
		draw_string(ThemeKit.CONSOLE, Vector2(439., bottom / unit + 41.) * unit, hint,
			HORIZONTAL_ALIGNMENT_LEFT, chart.size.x - 450. * unit, roundi(15 * unit), Color("9fc9dc"))


func _overview() -> void:
	chart.reset()
	for button in switches:
		button.button_pressed = true
	if chart.pan_mode:
		_toggle_pan()
	_browse(0)


func _browse(which: int, next_page := 0, keep_query := false) -> void:
	layer_panel.hide()
	cluster = []
	if not keep_query:
		search.text = ""
	tab = which
	page = next_page
	chart.unfocus()
	var filtered := tab in [0,3] and not search.text.strip_edges().is_empty()
	if filtered and tab == 3:
		switches[2].button_pressed = true
	chart.filter_markers(_group() if filtered else [], filtered, tab)
	_populate()


func _crowd(entries: Array) -> void:
	if full_map:
		_toggle_index()
	cluster = entries
	cluster_page = 0
	_populate()


func _clear_crowd() -> void:
	cluster = []
	_populate()


func _cluster_rows() -> void:
	_row("‹   Back", Catalog.CYAN, _clear_crowd)
	_text("%d nearby objects" % cluster.size(), 19, Color.WHITE, true)
	_text("Select a contact to inspect it.", 16, Catalog.CYAN)
	var first := cluster_page * PAGE_SIZE
	if first > 0:
		_row("‹   Previous", Catalog.CYAN, _cluster_step.bind(-1))
	for i in range(first, mini(first + PAGE_SIZE, cluster.size())):
		var item: Dictionary = cluster[i]
		_row("%s   /   %d m" % [item.title, roundi(item.distance)], item.tint, _inspect.bind(item))
	if first + PAGE_SIZE < cluster.size():
		_row("Next   ›", Catalog.CYAN, _cluster_step.bind(1))


func _cluster_step(delta: int) -> void:
	cluster_page += delta
	_populate()


func _group() -> Array:
	var group: Array = catalog.groups[tab]
	var query := search.text.strip_edges()
	if tab not in [0,3] or query.is_empty():
		return group
	return group.filter(func(entry):
		if str(entry.title).containsn(query) or catalog.category(entry).containsn(query):
			return true
		if entry.kind == "planet":
			var life: Dictionary = Catalog.Sortie.Fauna.SPECIES.get(entry.source.id,{})
			if str(life.get("hunter","")).containsn(query) or str(life.get("grazer","")).containsn(query):
				return true
			for item in Catalog.Sortie.Atlas.WORLDS.get(entry.source.id,[])+Catalog.Sortie.Atlas.EXTRAS.get(entry.source.id,[]):
				if str(item.get("label","")).containsn(query) or str(item.name).containsn(query):
					return true
		for id in entry.source.get("loads", {}):
			if entry.source.loads[id] > 0 and catalog.sim.resource_name(id).containsn(query):
				return true
		return false
	)


func _inspect(entry: Dictionary) -> void:
	layer_panel.hide()
	if full_map:
		_toggle_index()
	if chart.selected.is_empty():
		source_tab = tab
		source_page = page
		source_query = search.text
		source_cluster = cluster
		source_cluster_page = cluster_page
		scroll_memory = scroll.scroll_vertical
	cluster = []
	tab = entry.tab
	var index := _group().find(entry)
	if index < 0:
		search.text = ""
		index = catalog.groups[tab].find(entry)
	page = index / PAGE_SIZE
	chart.filter_markers([], false)
	chart.focus(entry)
	_populate()


func _return_index() -> void:
	search.text = source_query
	_browse(source_tab, source_page, true)
	if not source_cluster.is_empty():
		cluster = source_cluster
		cluster_page = source_cluster_page
		_populate()
	scroll.set_deferred("scroll_vertical", scroll_memory)


func _step(delta: int) -> void:
	if chart.selected.is_empty() or not cluster.is_empty():
		return
	var group := _group()
	var at := group.find(chart.selected)
	if at >= 0:
		_inspect(group[posmod(at + delta, group.size())])


func _text(value: String, px: int, color: Color, title := false) -> void:
	var label := ThemeKit.label(value, roundi(px * unit), color)
	label.add_theme_font_override("font", ThemeKit.DISPLAY if title else ThemeKit.CONSOLE)
	rows.add_child(label)


func _row(title: String, tint: Color, callback: Callable) -> Button:
	var button := ThemeKit.button(title)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.custom_minimum_size.y = 48. * unit
	button.add_theme_color_override("font_color", tint)
	button.add_theme_font_size_override("font_size", roundi(18. * unit))
	button.pressed.connect(callback)
	rows.add_child(button)
	return button


func _button(parent: HBoxContainer, title: String, callback: Callable, weight := 1.) -> Button:
	var button := ThemeKit.button(title)
	button.custom_minimum_size.y = 43. * unit
	button.size_flags_stretch_ratio = weight
	button.add_theme_font_size_override("font_size", roundi(17. * unit))
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _preview(mark: Dictionary) -> void:
	chart.toggle_route(mark)
	_populate()


func _approach(id: String) -> void:
	approach.emit(id,chart.planet.pin())


func _detail(entry: Dictionary) -> void:
	var nav := HBoxContainer.new()
	rows.add_child(nav)
	_button(nav, "‹  Back", _return_index, 1.1)
	_button(nav, "Prev", _step.bind(-1)).disabled = _group().size() <= 1
	_button(nav, "Next", _step.bind(1)).disabled = _group().size() <= 1
	_text(entry.title, 23, entry.tint, true)
	_text("%s    /    %d m" % [catalog.category(entry).to_upper(), roundi(entry.distance)], 16, Color("c5d3e3"))
	var mark := catalog.destination(entry)
	if not mark.is_empty():
		var controls := HBoxContainer.new()
		rows.add_child(controls)
		preview = _button(controls, "Route" if chart.route.is_empty() else "Close-up", _preview.bind(mark))
		preview.add_theme_color_override("font_color", Catalog.GOLD)
		preview.disabled = entry.distance < 1.
		if entry.kind == "planet" and entry.source.has("radius_km") and entry.source.id in Catalog.Sortie.SITES:
			var near := Catalog.Sortie.in_range(catalog.sim, entry.source)
			action = _button(controls, "Landing map" if near else "Set course", _approach.bind(entry.source.id), 1.4)
		else:
			action = _button(controls, "Set course", navigate.emit.bind(mark), 1.4)
		action.add_theme_color_override("font_color", Catalog.JADE)
		action.disabled = catalog.sim.gather.active or catalog.sim.player.get("hurt_cd", 0.) > 0.
		if action.disabled:
			_text("Finish mining or leave combat to navigate.", 16, Catalog.GOLD)
		if not chart.route.is_empty():
			var leg: Vector3 = chart.route[1] - chart.route[0]
			var bearing := posmod(roundi(rad_to_deg(Vector2(leg.x, leg.z).angle()) + 90.), 360)
			var note := "First turn around a body" if chart.route.size() > 2 else "Direct approach"
			_text("PREVIEW    /    %03d°    /    %s" % [bearing, note], 16, Catalog.GOLD)
	if entry.kind == "planet":
		if chart.inspecting():
			_text("Drag to rotate. Tap a spot, then choose Terrain or zoom in.",16,Catalog.CYAN)
		var known := catalog.survey_count(entry)
		var total: int = entry.source.layers.size()
		_text("SURVEY    %d / %d" % [known, total], 15, Catalog.CYAN)
		var meter := HBoxContainer.new()
		rows.add_child(meter)
		for i in total:
			var cell := ColorRect.new()
			cell.size_flags_horizontal = SIZE_EXPAND_FILL
			cell.custom_minimum_size.y = 4. * unit
			cell.color = Catalog.JADE if i < known else Color("244961")
			meter.add_child(cell)
	for fact in catalog.facts(entry):
		_text(str(fact[0]).to_upper(), 14, Catalog.CYAN)
		_text(str(fact[1]), 18, Color("edf6ff"))


func _populate() -> void:
	for old in rows.get_children():
		rows.remove_child(old)
		old.queue_free()
	scroll.scroll_vertical = 0
	for i in tabs.size():
		tabs[i].add_theme_color_override("font_color", Catalog.CYAN if i == tab else Color("a6bacc"))
		tabs[i].add_theme_stylebox_override("normal", ThemeKit.card(Catalog.CYAN) if i == tab else theme.get_stylebox("normal", "Button"))
	var entry := chart.selected
	action = null
	preview = null
	search.placeholder_text = "Find worlds, wildlife or materials" if tab == 0 else "Find by name or material"
	search.visible = tab in [0,3] and entry.is_empty() and cluster.is_empty()
	var top := search.get_rect().end.y + 8. * unit if search.visible else search.position.y
	scroll.position = Vector2(search.position.x, top)
	scroll.size = Vector2(search.size.x, ledger.size.y - top - 12. * unit)
	if not cluster.is_empty():
		_cluster_rows()
		return
	if not entry.is_empty():
		_detail(entry)
		return
	var group := _group()
	var title := ["Planetary encyclopedia", "Navigation", "Ship registry", "Resource index"][tab] as String
	_text(title, 19, Color("f3f8ff"), true)
	var count := "%d objects   /   Select to inspect" % group.size()
	if tab == 0 and not group.is_empty():
		count = "%d planets   /   %d objects" % [group.filter(func(item): return item.kind == "planet").size(),group.size()]
	elif group.is_empty():
		count = "No matches. Try another name or material."
	_text(count, 16, Catalog.CYAN)
	var first := page * PAGE_SIZE
	if page > 0:
		_row("‹   Previous", Catalog.CYAN, _browse.bind(tab, page - 1, true))
	for i in range(first, mini(first + PAGE_SIZE, group.size())):
		var item: Dictionary = group[i]
		var detail := catalog.category(item) if tab == 0 else "%d m" % roundi(item.distance)
		if item.kind == "planet":
			detail += "   %d/%d" % [catalog.survey_count(item), item.source.layers.size()]
		var row := _row("%s    /    %s" % [item.title, detail], item.tint, _inspect.bind(item))
		if tab == 0:
			var art := "ash_lamp" if item.kind == "star" else "moon"
			if item.kind == "planet":
				art = str(item.source.get("style", item.source.id))
			if ResourceLoader.exists("res://world/renders/" + art + ".webp"):
				row.icon = SectorArt.texture(art)
				row.expand_icon = true
				row.custom_minimum_size.y = 54. * unit
				row.add_theme_constant_override("icon_max_width", roundi(39. * unit))
				row.add_theme_constant_override("h_separation", roundi(9. * unit))
				row.add_theme_font_size_override("font_size", roundi(16. * unit))
	if first + PAGE_SIZE < group.size():
		_row("Next   ›", Catalog.CYAN, _browse.bind(tab, page + 1, true))
	if tab == 0:
		_text("Drag to rotate. Select a world or its label to open the survey log.", 17, Color("a1bccf"))
		_text("Local flight paused", 16, Catalog.GOLD)


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		if search.has_focus():
			if event.pressed and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
				search.release_focus()
				get_viewport().set_input_as_handled()
			return
		if event.pressed and not event.echo:
			match event.keycode:
				KEY_M, KEY_ESCAPE:
					if layer_panel.visible:
						layer_panel.hide()
					elif not cluster.is_empty():
						_clear_crowd()
					else:
						dismissed.emit()
				KEY_LEFT, KEY_RIGHT:
					_step(-1 if event.keycode == KEY_LEFT else 1)
				KEY_BACKSPACE:
					if not cluster.is_empty():
						_clear_crowd()
					elif not chart.selected.is_empty():
						_return_index()
				KEY_EQUAL, KEY_KP_ADD:
					chart.zoom(.8)
				KEY_MINUS, KEY_KP_SUBTRACT:
					chart.zoom(1.25)
				KEY_HOME:
					_overview()
		get_viewport().set_input_as_handled()
