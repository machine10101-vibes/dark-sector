extends Control
## A single live specimen at a time, including on the touch layout.
signal closed
const SECTIONS := {"armor":"Armor","weapon":"Weapons","terrain":"Terrain","planets":"Planets",
	"environment":"Environment","ship":"Ships","upgrade":"Upgrades"}
var art := preload("res://ui/specimens.gd").new()
var tabs: Dictionary = Serde.load_json("res://data/guide.json")
var selector := OptionButton.new()
var choice := OptionButton.new()
var heading := ThemeKit.heading("",26)
var caption := ThemeKit.label("",18,Color("a6c9da"))
var index := ThemeKit.label("",19,Color("6de3ff"))
var host := SubViewportContainer.new()
var view := SubViewport.new()
var cam: Camera3D
var subject: Node3D
var section: String
var cursor := 0
var zoom := 1.
var finger := -1
var box := VBoxContainer.new()
var title_label := ThemeKit.heading("FIELD GUIDE",16)


func _button(label: String, action: Callable) -> Button:
	var key := ThemeKit.button(label)
	key.pressed.connect(action)
	return key


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color("081321")
	add_child(back)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(box)
	resized.connect(_layout)
	box.add_theme_constant_override("separation",9)
	var top := HBoxContainer.new()
	box.add_child(top)
	top.add_child(title_label)
	index.size_flags_horizontal = SIZE_EXPAND_FILL
	index.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(index)
	top.add_child(_button("Back",closed.emit))
	var picks := HBoxContainer.new()
	box.add_child(picks)
	for select in [selector,choice]:
		picks.add_child(select)
		select.fit_to_longest_item = false
		select.clip_text = true
		select.size_flags_horizontal = SIZE_EXPAND_FILL
		select.add_theme_font_override("font",ThemeKit.CONSOLE)
		select.get_popup().add_theme_font_override("font",ThemeKit.CONSOLE)
	choice.size_flags_stretch_ratio = 1.68
	for key in SECTIONS:
		selector.add_item(SECTIONS[key])
	selector.item_selected.connect(_section)
	choice.item_selected.connect(_choose)
	host.stretch = true
	host.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(host)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_DISABLED if ScreenKit.wants_touch() else Viewport.MSAA_2X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	host.add_child(view)
	cam = art.studio(view)
	host.gui_input.connect(_drag)
	host.resized.connect(_resize)
	for label in [heading,caption]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	caption.add_theme_font_override("font",ThemeKit.CONSOLE)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var controls := HBoxContainer.new()
	box.add_child(controls)
	var prev := _button("‹  Prev",func(): _choose(cursor-1))
	prev.size_flags_horizontal = SIZE_EXPAND_FILL
	controls.add_child(prev)
	controls.add_child(_button("−",_zoom.bind(.8)))
	controls.add_child(_button("Reset",func(): _choose(cursor)))
	controls.add_child(_button("+",_zoom.bind(1.25)))
	var next := _button("Next  ›",func(): _choose(cursor+1))
	next.size_flags_horizontal = SIZE_EXPAND_FILL
	controls.add_child(next)
	_layout()
	_section(0)


func _section(n: int) -> void:
	section = SECTIONS.keys()[n]
	choice.clear()
	for title in tabs[section].values():
		choice.add_item(title)
	_choose(0)


func _choose(n: int) -> void:
	if subject:
		subject.free()
	cursor = posmod(n,tabs[section].size())
	choice.select(cursor)
	var id: String = tabs[section].keys()[cursor]
	subject = art.exhibit(view,section,id)
	index.text = "%02d  /  %02d" % [cursor+1,choice.item_count]
	heading.text = tabs[section][id]
	caption.text = art.description if not art.description.is_empty() else "Drag to rotate    /    Use + and − to zoom"
	zoom = 1.
	_resize()


func _zoom(factor: float) -> void:
	zoom = clampf(zoom*factor,.54,3.5)
	_resize()


func _layout() -> void:
	# Keep the controls in CSS pixels even with a 1280-wide virtual canvas.
	var factor := minf(ScreenKit.view_per_window(),minf(size.x/388.,size.y/315.))
	if factor<=0.:
		return
	# Size the fonts directly. Scaling the whole control magnifies a low
	# resolution glyph atlas when the virtual canvas is wider than the phone.
	box.position = Vector2.ONE*12.*factor
	box.size = size-box.position*2.
	box.add_theme_constant_override("separation",roundi(8.*factor))
	var narrow := size.x/factor<620.
	for item in [title_label,index,heading,caption]:
		var px := 17.
		if item==title_label:
			px = 13. if narrow else 20.
		if item==heading:
			px = 19. if narrow else 26.
		item.add_theme_font_size_override("font_size",roundi(px*factor))
		item.custom_minimum_size.y = (26. if item==caption else px+8.)*factor
	for row in box.get_children():
		if row is HBoxContainer:
			row.add_theme_constant_override("separation",roundi(5.*factor))
			for key in row.get_children():
				if key is Button:
					key.add_theme_font_size_override("font_size",roundi(17.*factor))
					key.custom_minimum_size = Vector2(98 if key is OptionButton else 47,48)*factor
	for select in [selector,choice]:
		var popup: PopupMenu = select.get_popup()
		popup.add_theme_font_size_override("font_size",roundi(17.*factor))
		popup.add_theme_constant_override("v_separation",roundi(18.*factor))
		popup.max_size = Vector2i(Vector2(500,360)*factor)
	var compact := size.y/factor<510.
	heading.visible = not compact
	caption.visible = not compact
	_resize()


func _resize() -> void:
	if cam and host.size.x>0:
		cam.size = maxf(3.,5.1*host.size.y/host.size.x)/zoom


func _drag(event: InputEvent) -> void:
	var delta := Vector2.ZERO
	if event is InputEventScreenTouch:
		if event.pressed and finger<0:
			finger = event.index
		elif not event.pressed and event.index==finger:
			finger = -1
	elif event is InputEventScreenDrag and finger==event.index:
		delta = event.relative
	elif event is InputEventMouseMotion and finger<0 and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		delta = event.relative
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom(1.14 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .877)
	if subject and delta!=Vector2.ZERO:
		subject.rotate_y(delta.x*.009)
		subject.rotate_x(delta.y*.009)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()


func _exit_tree() -> void:
	art.dispose()
