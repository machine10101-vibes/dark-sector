extends Node

## Account session, mothership roster, and World 1 presence.
## The browser build talks to the same origin when the game is served by the
## online host, and to the Render host when the page is on GitHub Pages.

signal finished(path: String, ok: bool, data: Dictionary)

const RENDER_API := "https://dark-sector-online.onrender.com"
const PAGES_PREFIX := "/dark-sector"

var token := ""
var email := ""
var mothership_id := ""
var world_id := ""
var api_base := ""
var pilots: Array = []
var busy := false

var _http: HTTPRequest
var _live: HTTPRequest
var _queue: Array = []
var _active := ""
var _live_busy := false
var _pending_events: Array = []
var _since := 0
var _sync_clock := 0.0


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 20.0
	add_child(_http)
	_http.request_completed.connect(_done)
	_live = HTTPRequest.new()
	_live.timeout = 8.0
	add_child(_live)
	_live.request_completed.connect(_live_done)
	api_base = _default_base()
	_restore()
	_load_config()


func signed_in() -> bool:
	return token != ""


func in_world() -> bool:
	return world_id != "" and mothership_id != ""


func register(next_email: String, password: String) -> void:
	_enqueue("POST", "/api/register", {"email": next_email, "password": password}, false)


func login(next_email: String, password: String) -> void:
	_enqueue("POST", "/api/login", {"email": next_email, "password": password}, false)


func logout() -> void:
	if token != "":
		_enqueue("POST", "/api/logout", {}, true)
	_clear_session()


func refresh_session() -> void:
	if token == "":
		finished.emit("/api/session", false, {"error": "Sign in to continue."})
		return
	_enqueue("GET", "/api/session", {}, true)


func list_motherships() -> void:
	_enqueue("GET", "/api/motherships", {}, true)


func create_mothership(class_id: String) -> void:
	_enqueue("POST", "/api/motherships", {"class_id": class_id}, true)


func list_worlds() -> void:
	_enqueue("GET", "/api/worlds", {}, true)


func enter_world(next_world: String, ship_id: String) -> void:
	mothership_id = ship_id
	_enqueue("POST", "/api/worlds/%s/enter" % next_world, {"mothership_id": ship_id}, true)


func leave_world() -> void:
	if world_id != "":
		_enqueue("POST", "/api/worlds/%s/leave" % world_id, {}, true)
	world_id = ""
	pilots.clear()
	_pending_events.clear()
	_since = 0


func report_world(event: Dictionary) -> void:
	if not in_world():
		return
	if _pending_events.size() >= 24:
		_pending_events.pop_front()
	_pending_events.append(event)


func push_save(save: Dictionary) -> void:
	if not signed_in() or mothership_id == "":
		return
	var kept: Array = []
	for job in _queue:
		if not str(job.path).ends_with("/save"):
			kept.append(job)
	_queue = kept
	_enqueue("PUT", "/api/motherships/%s/save" % mothership_id, {"save": save}, true)


func _process(delta: float) -> void:
	if not in_world() or Game.sim == null or Game.duel:
		return
	_sync_clock += delta
	if _sync_clock >= 0.18:
		_sync_clock = 0.0
		_send_live()


func _send_live() -> void:
	if _live_busy or api_base == "":
		return
	var ship: Dictionary = Game.sim.player
	var events := _pending_events.duplicate(true)
	_pending_events.clear()
	_live_busy = true
	var headers := PackedStringArray(["Content-Type: application/json"])
	if token != "":
		headers.append("Authorization: Bearer %s" % token)
	var body := {
		"x": ship.pos.x,
		"y": ship.pos.y,
		"rot": ship.rot,
		"vx": ship.vel.x,
		"vy": ship.vel.y,
		"hp": ship.hp,
		"thrusting": bool(ship.get("thrusting", false)),
		"shield": Game.sim.salvo.shield,
		"since": _since,
		"events": events,
	}
	var err := _live.request(api_base + "/api/worlds/%s/sync" % world_id, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		_live_busy = false
		for event in events:
			_pending_events.append(event)


func _live_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_live_busy = false
	# A timeout or an empty response carries no new world snapshot. Preserve
	# the last sequence and pilots so the next poll can resume from there.
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300 or body.is_empty():
		return
	var packet := JSON.new()
	if packet.parse(body.get_string_from_utf8()) != OK or typeof(packet.data) != TYPE_DICTIONARY:
		return
	var data: Dictionary = packet.data
	_since = int(data.get("seq", _since))
	if data.has("pilots"):
		pilots = data.pilots
		if Game.sim != null:
			Game.sim.sync_pilots(pilots)
	if Game.sim != null:
		for row in data.get("events", []):
			if typeof(row) == TYPE_DICTIONARY:
				Game.sim.play_world_event(row)


func _default_base() -> String:
	if OS.has_feature("android"):
		return RENDER_API
	if OS.has_feature("web"):
		var origin := str(JavaScriptBridge.eval("window.location.origin", true))
		var path := str(JavaScriptBridge.eval("window.location.pathname", true))
		if path.begins_with(PAGES_PREFIX):
			return RENDER_API
		return origin
	var local := OS.get_environment("DARK_SECTOR_API")
	if local != "":
		return local
	return "http://127.0.0.1:8787"


func _load_config() -> void:
	if not OS.has_feature("web"):
		return
	var path := str(JavaScriptBridge.eval("window.location.pathname", true))
	if not path.begins_with(PAGES_PREFIX):
		return
	var request := HTTPRequest.new()
	add_child(request)
	request.request_completed.connect(func(_result, code, _headers, body):
		request.queue_free()
		if code != 200:
			return
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		if typeof(parsed) == TYPE_DICTIONARY and str(parsed.get("api", "")) != "":
			api_base = str(parsed.api).rstrip("/")
	)
	request.request(str(JavaScriptBridge.eval("new URL('config.json', document.baseURI).href", true)))


func _restore() -> void:
	if OS.has_feature("web"):
		var stored := str(JavaScriptBridge.eval("localStorage.getItem('ds_session') || ''", true))
		var parts := stored.split("|")
		if parts.size() == 2 and parts[0].length() == 64:
			token = parts[0]
			email = parts[1]
		return
	if FileAccess.file_exists("user://dark_sector_session.txt"):
		var file := FileAccess.open("user://dark_sector_session.txt", FileAccess.READ)
		if file != null:
			var parts := file.get_as_text().strip_edges().split("|")
			if parts.size() == 2 and parts[0].length() == 64:
				token = parts[0]
				email = parts[1]


func _store() -> void:
	var packed := "%s|%s" % [token, email]
	if OS.has_feature("web"):
		JavaScriptBridge.eval("localStorage.setItem('ds_session', %s)" % JSON.stringify(packed), true)
		return
	var file := FileAccess.open("user://dark_sector_session.txt", FileAccess.WRITE)
	if file != null:
		file.store_string(packed)


func _clear_session() -> void:
	token = ""
	email = ""
	mothership_id = ""
	world_id = ""
	pilots.clear()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("localStorage.removeItem('ds_session')", true)
	elif FileAccess.file_exists("user://dark_sector_session.txt"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://dark_sector_session.txt"))


func _enqueue(method: String, path: String, body: Dictionary, auth: bool) -> void:
	_queue.append({"method": method, "path": path, "body": body, "auth": auth})
	_pump()


func _pump() -> void:
	if busy or _queue.is_empty():
		return
	var job: Dictionary = _queue.pop_front()
	busy = true
	_active = str(job.path)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if job.auth and token != "":
		headers.append("Authorization: Bearer %s" % token)
	var payload := "" if job.method == "GET" else JSON.stringify(job.body)
	var method := HTTPClient.METHOD_GET
	match str(job.method):
		"POST":
			method = HTTPClient.METHOD_POST
		"PUT":
			method = HTTPClient.METHOD_PUT
	var err := _http.request(api_base + str(job.path), headers, method, payload)
	if err != OK:
		busy = false
		finished.emit(_active, false, {"error": "The Reach server did not answer."})
		_pump()


func _done(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	busy = false
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	var data: Dictionary = parsed if typeof(parsed) == TYPE_DICTIONARY else {}
	var ok := code >= 200 and code < 300
	if not ok and not data.has("error"):
		data["error"] = "The Reach server refused that request."
	if ok and (_active == "/api/login" or _active == "/api/register"):
		token = str(data.get("token", ""))
		email = str(data.get("email", ""))
		_store()
	if ok and _active.ends_with("/enter"):
		world_id = str(data.get("world", {}).get("id", "world-1"))
		_since = 0
		_pending_events.clear()
	if ok and _active.ends_with("/presence") and data.has("pilots"):
		pilots = data.pilots
		if Game.sim != null:
			Game.sim.sync_pilots(pilots)
	if code == 401:
		_clear_session()
	finished.emit(_active, ok, data)
	_pump()
