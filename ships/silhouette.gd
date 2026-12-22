class_name Silhouette
extends RefCounted

## Orthographic Cycles renders. Bounds and engine seats come from the same
## model as the pixels, in local metres about the simulation pivot (+X bow).
const ART := "res://ships/renders/"
const TRAFFIC := {
	"cutter": ["cutter", "cutter_53"],
	"skiff": ["skiff", "skiff_18", "skiff_19"],
}
# Forward deck shoes: local X, height, starboard offset and uniform scale.
const SPINES := {
	# Port keeps the mast visible beside the raised spine in the default orbit.
	"vesper": Vector4(22, 4.6, -6.2, 0.96),
	"anvil": Vector4(15, 6.6, 12, 0.76),
	"kestrel": Vector4(24, 6.0, 6.2, 0.94),
}
const UNDER_DECK := ["plate", "composite", "sponson"]
static var catalog: Dictionary = Serde.load_json(ART + "fleet.json")
static var _textures: Dictionary = {}
static var _wash: GradientTexture2D
const CYAN := Color("69def2")
const AMBER := Color("ffc076")
const STEEL := Color("9fbac9")


static func hull_of(unit: Dictionary) -> String:
	# Saved agent IDs keep individual liveries on both living ships and wrecks.
	var id := str(unit.get("class_id", "skiff"))
	if TRAFFIC.has(id):
		var index := str(unit.get("agent_id", "")).get_slice(":", 2)
		if index.is_valid_int() and int(index) >= 0 and int(index) < TRAFFIC[id].size():
			return TRAFFIC[id][int(index)]
	return id


static func shapes_of(defs: Dictionary, module_ids: Array) -> Array:
	var shapes: Array = []
	for module_id in module_ids:
		var shape := str(defs.modules.get(module_id, {}).get("shape", ""))
		if catalog.has(shape):
			shapes.append(shape)
	return shapes


static func texture(id: String) -> Texture2D:
	if not _textures.has(id):
		_textures[id] = load(ART + id + ".webp")
	return _textures[id]


static func portrait(id: String) -> Texture2D:
	# Only hold large portraits for as long as the UI displays them.
	return load(ART + id + "_portrait.webp")


static func _rect(id: String) -> Rect2:
	var b: Array = catalog[id].bounds
	return Rect2(b[0], b[1], b[2], b[3])


static func fitting_id(id: String, shape: String) -> String:
	# The belt lengths, plate counts and liveries differ, not just the beam.
	var variant := id + "_" + shape
	return variant if catalog.has(variant) else shape


static func mount(id: String, shape: String) -> Transform3D:
	if shape in ["coil", "lance"] and SPINES.has(id):
		var seat: Vector4 = SPINES[id]
		return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * seat.w), Vector3(seat.x, seat.y, seat.z))
	if shape == "booster":
		# Align the pair with the outboard bells, not the longest engine.
		var outer: Array = catalog[id].jets[0]
		for jet in catalog[id].jets:
			if absf(jet[1]) > absf(outer[1]):
				outer = jet
		var scale := absf(outer[1]) / absf(catalog.booster.jets[0][1])
		return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale), Vector3(outer[0], 0, 0))
	return Transform3D.IDENTITY


static func exhaust_seats(id: String, shapes: Array) -> Array:
	if not shapes.has("booster"):
		return catalog[id].jets
	var transform := mount(id, "booster")
	var scale := transform.basis.get_scale().x
	var seats := []
	for jet in catalog.booster.jets:
		seats.append([transform.origin.x + jet[0] * scale, jet[1] * scale, jet[2] * scale])
	# The Needle and Barn still have working inboard drives.
	for jet in catalog[id].jets:
		if not is_equal_approx(absf(jet[1]), absf(seats[0][1])):
			seats.append(jet)
	return seats


static func warm_jet(id: String, jet: Array) -> bool:
	return id.begins_with("skiff") or (id == "anvil" and jet in catalog[id].jets)


static func _fitting(id: String, shape: String) -> Rect2:
	var rect := _rect(fitting_id(id, shape))
	var transform := mount(id, shape)
	var scale := transform.basis.get_scale().x
	var offset := Vector2(transform.origin.x, transform.origin.z)
	return Rect2(rect.position * scale + offset, rect.size * scale)


static func bounds(id: String, shapes: Array = []) -> Rect2:
	var result := _rect(id)
	for shape in shapes:
		result = result.merge(_fitting(id, shape))
	return result


# A soft pool of work light shared by the register and the much smaller fit plates.
static func light(ci: CanvasItem, frame: Rect2, color: Color) -> void:
	if _wash == null:
		_wash = GradientTexture2D.new()
		_wash.width = 256
		_wash.height = 256
		_wash.fill = GradientTexture2D.FILL_RADIAL
		_wash.fill_from = Vector2(0.5, 0.5)
		_wash.fill_to = Vector2(1.0, 0.5)
		_wash.gradient = Gradient.new()
		_wash.gradient.colors = PackedColorArray([Color.WHITE, Color(Color.WHITE, 0.0)])
	ci.draw_texture_rect(_wash, frame, false, color)


static func corners(ci: CanvasItem, frame: Rect2, color: Color, length: float) -> void:
	for direction in [Vector2.ONE, -Vector2.ONE, Vector2(-1, 1), Vector2(1, -1)]:
		var p: Vector2 = (frame.get_center() - frame.size * direction * 0.5).round()
		ci.draw_line(p, p + Vector2.RIGHT * direction.x * length, color)
		ci.draw_line(p, p + Vector2.DOWN * direction.y * length, color)


static func drafting_grid(ci: CanvasItem, frame: Rect2, step: int) -> void:
	ci.draw_rect(frame, Color("06111d"))
	light(ci, frame, Color("194967b0"))
	var center := frame.get_center().round()
	var rule := Color("669cbb20")
	for x in range(int(center.x - frame.position.x) % step, int(frame.size.x), step):
		var start := frame.position + Vector2(x, 0)
		ci.draw_line(start, start + Vector2(0, frame.size.y), rule)
	for y in range(int(center.y - frame.position.y) % step, int(frame.size.y), step):
		var start := frame.position + Vector2(0, y)
		ci.draw_line(start, start + Vector2(frame.size.x, 0), rule)
	ci.draw_rect(frame, Color("245168"), false, 1.0)
	corners(ci, frame, Color(CYAN, 0.83), step * 0.44)


static func preview(ci: Control, id: String, shapes: Array, hp_ratio: float = 1.0,
		comparison_size: Vector2 = Vector2.ZERO, region: Rect2 = Rect2(), highlight := "") -> void:
	if region == Rect2():
		region = Rect2(Vector2.ZERO, ci.size)
	var area := bounds(id, shapes)
	var frame := area.size.max(comparison_size)
	var scale := minf(region.size.x / frame.x, region.size.y / frame.y) * 0.93
	if scale <= 0:
		return
	var pivot := region.get_center() - area.get_center() * scale
	var depth := clampf(area.size.y * scale * 0.035, 2.0, 12.0)
	draw(ci, pivot + Vector2.DOWN * depth, 0, id, shapes, scale, 1.0, false, Color("010409b8"))
	draw(ci, pivot, 0, id, shapes, scale, hp_ratio)
	for seat in exhaust_seats(id, shapes):
		var p := pivot + Vector2(seat[0], seat[1]) * scale
		var glow := Vector2(1.2, 2.0) * float(seat[2]) * scale
		light(ci, Rect2(p - glow, glow * 2), Color(AMBER if warm_jet(id, seat) else CYAN, 0.45))
	if highlight != "" and highlight in shapes:
		var part := _fitting(id, highlight)
		var box := Rect2(pivot + part.position * scale, part.size * scale)
		# Frame the outboard pieces, not the empty space between them.
		if highlight in UNDER_DECK or highlight in ["booster", "blister"]:
			var side := Vector2(box.size.x, box.size.y * 0.30)
			corners(ci, Rect2(box.position, side).grow(3), AMBER, 6)
			corners(ci, Rect2(box.end - side, side).grow(3), AMBER, 6)
		else:
			corners(ci, box.grow(3), AMBER, 6)


static func draw(ci: CanvasItem, origin: Vector2, rot: float, id: String, shapes: Array = [],
		scale: float = 1.0, hp_ratio: float = 1.0, thrusting: bool = false, tint: Color = Color.WHITE) -> void:
	ci.draw_set_transform(origin, rot, Vector2.ONE * scale)
	var wear := clampf(1.0 - hp_ratio, 0, 1)
	var paint := Color.WHITE.lerp(Color("956859"), wear * wear) * tint
	if thrusting:
		_exhaust(ci, id, shapes)
	# Keep the deck, yard fittings and engines visible regardless of build order.
	for shape in shapes:
		if shape in UNDER_DECK:
			ci.draw_texture_rect(texture(fitting_id(id, shape)), _fitting(id, shape), false, paint)
	ci.draw_texture_rect(texture(id), _rect(id), false, paint)
	for shape in shapes:
		if shape not in UNDER_DECK:
			ci.draw_texture_rect(texture(fitting_id(id, shape)), _fitting(id, shape), false, paint)
	if hp_ratio < 0.72:
		var size := _rect(id).size
		var crack := PackedVector2Array()
		for p in [Vector2(-0.13, -0.13), Vector2(-0.02, -0.04), Vector2(-0.04, 0.05), Vector2(0.1, 0.14)]:
			crack.append(p * size)
		ci.draw_polyline(crack, Color("201719"), 1.15, true)
		ci.draw_polyline(crack, Color("da6d41"), 0.35, true)
	ci.draw_set_transform(Vector2.ZERO)


static func _exhaust(ci: CanvasItem, id: String, shapes: Array) -> void:
	var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.035) * 0.09
	for jet in exhaust_seats(id, shapes):
		var color := Color("ff813e") if warm_jet(id, jet) else Color("52cfff")
		var center := Vector2(jet[0], jet[1])
		var r := float(jet[2])
		var tail := Vector2.LEFT * r * pulse * 6.0
		for layer in 3:
			var edge: Vector2 = Vector2.DOWN * r * [1.35, 0.84, 0.41][layer]
			var end := center + tail * (1.16 - layer * 0.29)
			ci.draw_colored_polygon(PackedVector2Array([center + edge, end, center - edge]),
				[Color(color, 0.22), color, Color.WHITE][layer])
