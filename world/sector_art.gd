class_name SectorArt
extends RefCounted

## Shared by the helm, title screen and cargo panels. Nodes never own textures.
static var _textures: Dictionary = {}


static func texture(id: String) -> Texture2D:
	if not _textures.has(id):
		_textures[id] = load("res://world/renders/" + id + ".webp")
	return _textures[id]


static func sprite(ci: CanvasItem, id: String, pos: Vector2, width: float, rot := 0.0, tint := Color.WHITE) -> void:
	var image := texture(id)
	var size := image.get_size() * (width / image.get_width())
	ci.draw_set_transform(pos, rot)
	ci.draw_texture_rect(image, Rect2(-size * 0.5, size), false, tint)
	ci.draw_set_transform(Vector2.ZERO)


static func sky(ci: CanvasItem, view: Rect2, camera := Vector2.ZERO) -> void:
	var image := texture("reach")
	var ratio := view.size / image.get_size()
	var size := image.get_size() * maxf(ratio.x, ratio.y) * 1.14
	var drift := Vector2(sin(camera.x * 0.00038), sin(camera.y * 0.00038))
	var center := view.get_center() - drift * view.size * 0.06
	ci.draw_texture_rect(image, Rect2(center - size * 0.5, size), false, Color("c1cad9"))


static func ring(ci: CanvasItem, pos: Vector2, radius: float, near_side: bool) -> void:
	var image := texture("rings")
	var half := image.get_size() * Vector2(1, 0.5)
	var source := Rect2(Vector2(0, half.y if near_side else 0), half)
	var size := Vector2(4, 0.64) * radius
	var target := Rect2(Vector2(-size.x * 0.5, 0.0 if near_side else -size.y), size)
	# Draw the bottom half in front of the planet, with a shared line of nodes.
	ci.draw_set_transform(pos, -0.27)
	ci.draw_texture_rect_region(image, target, source)
	ci.draw_set_transform(Vector2.ZERO)
