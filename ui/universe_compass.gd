extends Control

signal dismissed
signal approach(id: String)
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


func open(sim: SectorSim, stage) -> void:
	theme = ThemeKit.build()
	catalog = Catalog.new(sim)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(chart)
	chart.picked.connect(_inspect)
	chart.start(catalog, stage)
	add_child(heading)
	heading.text = str(sim.defs.system.name).to_upper() + "   /   UNIVERSE"
	heading.add_theme_font_override("font", ThemeKit.DISPLAY)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.clip_text = true
	add_child(back)
	back.pressed.connect(dismissed.emit)
	add_child(ledger)
	ledger.add_theme_stylebox_override("panel", ThemeKit.slot(Catalog.CYAN))
	ledger.add_child(search)
	search.placeholder_text = "Find by name or material"
	search.clear_button_enabled = true
	search.add_theme_font_override("font", ThemeKit.CONSOLE)
	search.text_changed.connect(func(_value): _browse(3, 0, true))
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
	resized.connect(_fit)
	_fit()


func _tool(title: String, action: Callable) -> void:
	var button := ThemeKit.button(title)
	button.pressed.connect(action)
	tools.append(button)
	add_child(button)


func _toggle_pan() -> void:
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
	chart.size = Vector2(size.x if tall else size.x - width, (ledger.position.y if tall else size.y) - top * 2.)
	chart.fit(unit)
	heading.position = Vector2(pad * 1.5, pad)
	heading.size = Vector2(size.x - 200. * unit, bar)
	heading.add_theme_font_size_override("font_size", roundi((15 if tall else 19) * unit))
	_place(back, Vector2(size.x - 163. * unit, pad), Vector2(151. * unit, bar))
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


func _draw() -> void:
	if catalog == null:
		return
	draw_rect(Rect2(0, 0, size.x, chart.position.y), Color("04101dfb"))
	var bottom := chart.get_rect().end.y
	draw_rect(Rect2(0, bottom, chart.size.x, chart.position.y), Color("04101dfb"))
	if chart.size.x > 768. * unit:
		var hint := "Drag to orbit   /   Right-drag to pan   /   Wheel to zoom"
		if touch:
			hint = "Pinch to zoom   /   Two fingers to pan"
		elif chart.pan_mode:
			hint = "Drag to pan   /   Wheel to zoom"
		draw_string(ThemeKit.CONSOLE, Vector2(439., bottom / unit + 41.) * unit, hint,
			HORIZONTAL_ALIGNMENT_LEFT, chart.size.x - 450. * unit, roundi(15 * unit), Color("9fc9dc"))


func _overview() -> void:
	chart.reset()
	_browse(0)


func _browse(which: int, next_page := 0, keep_query := false) -> void:
	if not keep_query:
		search.clear()
	tab = which
	page = next_page
	chart.selected = {}
	chart.queue_redraw()
	_populate()


func _group() -> Array:
	var group: Array = catalog.groups[tab]
	var query := search.text.strip_edges()
	if tab != 3 or query.is_empty():
		return group
	return group.filter(func(entry):
		if str(entry.title).containsn(query) or catalog.category(entry).containsn(query):
			return true
		for id in entry.source.get("loads", {}):
			if catalog.sim.resource_name(id).containsn(query):
				return true
		return false
	)


func _inspect(entry: Dictionary) -> void:
	tab = entry.tab
	var index := _group().find(entry)
	if index < 0:
		search.clear()
		index = catalog.groups[tab].find(entry)
	page = index / PAGE_SIZE
	chart.focus(entry)
	_populate()


func _text(value: String, px: int, color: Color, title := false) -> void:
	var label := ThemeKit.label(value, roundi(px * unit), color)
	label.add_theme_font_override("font", ThemeKit.DISPLAY if title else ThemeKit.CONSOLE)
	rows.add_child(label)


func _row(title: String, tint: Color, callback: Callable) -> void:
	var button := ThemeKit.button(title)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.custom_minimum_size.y = 48. * unit
	button.add_theme_color_override("font_color", tint)
	button.add_theme_font_size_override("font_size", roundi(18. * unit))
	button.pressed.connect(callback)
	rows.add_child(button)


func _populate() -> void:
	for old in rows.get_children():
		rows.remove_child(old)
		old.queue_free()
	scroll.scroll_vertical = 0
	for i in tabs.size():
		tabs[i].add_theme_color_override("font_color", Catalog.CYAN if i == tab else Color("a6bacc"))
		tabs[i].add_theme_stylebox_override("normal", ThemeKit.card(Catalog.CYAN) if i == tab else theme.get_stylebox("normal", "Button"))
	var entry := chart.selected
	search.visible = tab == 3 and entry.is_empty()
	var top := search.get_rect().end.y + 8. * unit if search.visible else search.position.y
	scroll.position = Vector2(search.position.x, top)
	scroll.size = Vector2(search.size.x, ledger.size.y - top - 12. * unit)
	if not entry.is_empty():
		_row("‹   " + Catalog.TABS[tab] + " index", Catalog.CYAN, _browse.bind(tab, page, true))
		_text(entry.title, 24, entry.tint, true)
		_text(catalog.category(entry).to_upper(), 16, Color("c5d3e3"))
		if entry.kind == "planet" and entry.source.has("radius_km") and entry.source.id in Catalog.Sortie.SITES:
			var near := Catalog.Sortie.in_range(catalog.sim, entry.source)
			_row("Choose landing site" if near else "Set course to " + entry.title, Catalog.JADE, approach.emit.bind(entry.source.id))
		for fact in catalog.facts(entry):
			_text(str(fact[0]).to_upper(), 14, Catalog.CYAN)
			_text(str(fact[1]), 18, Color("edf6ff"))
		return
	var group := _group()
	var title := ["Planetary encyclopedia", "Navigation", "Ship registry", "Resource index"][tab] as String
	_text(title, 19, Color("f3f8ff"), true)
	var count := "%d objects   /   Select to inspect" % group.size()
	if tab == 0:
		count = "%d charted objects   /   Select a world" % catalog.entries.size()
	elif group.is_empty():
		count = "No matches. Try another name or material."
	_text(count, 16, Catalog.CYAN)
	var first := page * PAGE_SIZE
	if page > 0:
		_row("‹   Previous", Catalog.CYAN, _browse.bind(tab, page - 1, true))
	for i in range(first, mini(first + PAGE_SIZE, group.size())):
		var item: Dictionary = group[i]
		var detail := catalog.category(item) if tab == 0 else "%d m" % item.distance
		_row("%s    /    %s" % [item.title, detail], item.tint, _inspect.bind(item))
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
					dismissed.emit()
				KEY_EQUAL, KEY_KP_ADD:
					chart.zoom(.8)
				KEY_MINUS, KEY_KP_SUBTRACT:
					chart.zoom(1.25)
				KEY_HOME:
					_overview()
		get_viewport().set_input_as_handled()
