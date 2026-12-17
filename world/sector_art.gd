class_name SectorArt
extends RefCounted

## Shared by the helm, title screen and cargo panels. Nodes never own textures.
static var _textures: Dictionary = {}


static func texture(id: String) -> Texture2D:
	if not _textures.has(id):
		_textures[id] = load("res://world/renders/" + id + ".webp")
	return _textures[id]


static func sky(ci: CanvasItem, view: Rect2, camera := Vector2.ZERO) -> void:
	var image := texture("reach")
	var ratio := view.size / image.get_size()
	var size := image.get_size() * maxf(ratio.x, ratio.y) * 1.14
	var drift := Vector2(sin(camera.x * 0.00038), sin(camera.y * 0.00038))
	var center := view.get_center() - drift * view.size * 0.06
	ci.draw_texture_rect(image, Rect2(center - size * 0.5, size), false, Color("c1cad9"))
