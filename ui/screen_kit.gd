class_name ScreenKit
extends RefCounted

## Finger-sized controls. The canvas stretch keeps a 1280-wide view, so a phone
## shrinks every pixel. Scale touch targets back up to a real finger.


## "touch" or "desk" pins the layout. Tests need it: a headless window has no size.
static var pinned := ""


static func view_per_window() -> float:
	var window := Vector2(DisplayServer.window_get_size())
	var view := Vector2(1280, 720)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		view = tree.root.get_visible_rect().size
	# Browser windows often report the canvas size, not the phone's CSS pixels.
	if OS.has_feature("web"):
		var css_w := float(JavaScriptBridge.eval("window.innerWidth || 0", true))
		if css_w > 1.0:
			window.x = css_w
	if window.x < 1.0:
		return 1.0
	return maxf(1.0, view.x / window.x)


static func finger() -> float:
	return 54.0 * view_per_window()


static func wants_touch() -> bool:
	if pinned != "":
		return pinned == "touch"
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		return true
	if DisplayServer.is_touchscreen_available():
		return true
	if OS.has_feature("web"):
		var css_w := float(JavaScriptBridge.eval("window.innerWidth || 0", true))
		if css_w > 1.0 and css_w < 900.0:
			return true
	return DisplayServer.window_get_size().x < 900


static func fullscreen_on() -> bool:
	if OS.has_feature("web"):
		var flag = JavaScriptBridge.eval("Boolean(document.fullscreenElement || document.webkitFullscreenElement)", true)
		return bool(flag)
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


static func toggle_fullscreen() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""
			(function () {
			  var root = document.documentElement;
			  var canvas = document.getElementById('canvas');
			  var target = canvas || root;
			  if (document.fullscreenElement || document.webkitFullscreenElement) {
			    var exit = document.exitFullscreen || document.webkitExitFullscreen;
			    if (exit) exit.call(document);
			  } else {
			    var req = target.requestFullscreen || target.webkitRequestFullscreen || root.requestFullscreen || root.webkitRequestFullscreen;
			    if (req) req.call(target.requestFullscreen ? target : root);
			  }
			})()
		""", true)
		return
	if fullscreen_on():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


static func fullscreen_label() -> String:
	return "Window" if fullscreen_on() else "Full screen"
