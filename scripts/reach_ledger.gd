class_name ReachLedger
extends RefCounted

## Local guild lock and world chart, in the sense of Monster Gate's ledger:
## one account opens the chart, and the chart adds or removes worlds, deposits and NPCs.
## The password is stored as a salted hash. The seed account is replaced when the guild changes it.
const SEED_EMAIL := "geniusshieldteam@gmail.com"
const SEED_SALT := "ashen-reach-ledger-v1"
const SEED_HASH := "a374be755747a31ac7c7759fc6ef88a2b7615c5cf9a73ac4b441d2b748ba4660"
const STYLES := ["cinder", "mire", "vellum"]
const TEAMS := ["vellum_compact", "red_keel", "drift"]

static var root := "user://"
static var session := ""
static var _base: Dictionary = {}


static func digest(salt: String, password: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(("%s\n%s" % [salt, password]).to_utf8_buffer())
	return ctx.finish().hex_encode()


static func sign_in(email: String, password: String) -> String:
	var rec := account()
	if _email(email) != _email(str(rec.email)) or digest(str(rec.salt), password) != str(rec.hash):
		session = ""
		return "That sign-in is not on the ledger."
	session = _email(str(rec.email))
	return ""


static func sign_out() -> void:
	session = ""


static func change_account(current_password: String, new_email: String, new_password: String) -> String:
	if session == "":
		return "Sign in first."
	var rec := account()
	if digest(str(rec.salt), current_password) != str(rec.hash):
		return "The current password does not match."
	var mail := _email(new_email)
	if not _email_ok(mail):
		return "Use a full email address."
	var password := new_password
	if password == "":
		password = current_password
	elif password.length() < 8 or password.length() > 72:
		return "Use 8 to 72 characters for the new password."
	var salt := "ashen-reach-ledger-%d" % int(Time.get_unix_time_from_system())
	var written := _write(_path("reach_ledger.json"), {"email": mail, "salt": salt, "hash": digest(salt, password)})
	if not written:
		return "The ledger would not take the new account."
	session = mail
	return ""


static func account() -> Dictionary:
	var data := _read(_path("reach_ledger.json"))
	var mail := _email(str(data.get("email", "")))
	var salt := str(data.get("salt", ""))
	var hash := str(data.get("hash", ""))
	if not _email_ok(mail) or salt == "" or hash.length() != 64:
		return {"email": SEED_EMAIL, "salt": SEED_SALT, "hash": SEED_HASH}
	return {"email": mail, "salt": salt, "hash": hash}


static func blank_chart() -> Dictionary:
	return {
		"environments": {"remove": [], "add": [], "edits": {}},
		"resources": {"remove": [], "add": [], "edits": {}},
		"npcs": {"remove": [], "add": [], "edits": {}},
	}


static func chart(defs: Dictionary) -> Dictionary:
	return sanitize(defs, _read(_path("reach_chart.json")))


static func commit(defs: Dictionary, doc: Dictionary) -> String:
	var clean := sanitize(defs, doc)
	if _worlds_left(defs, clean) < 1:
		return "The Reach needs at least one world."
	if not _write(_path("reach_chart.json"), clean):
		return "The chart would not take the edit."
	return ""


static func rows(defs: Dictionary) -> Dictionary:
	var doc := chart(defs)
	var snap: Dictionary = base(defs)
	var removed := {}
	for group in ["environments", "resources", "npcs"]:
		removed[group] = {}
		for id in doc[group].remove:
			removed[group][str(id)] = true
	var environments: Array = []
	for body in snap.planets:
		environments.append(_row("environments", body, "world", bool(removed.environments.has(body.id)), false))
	for entry in doc.environments.add:
		var pos := Vector2(float(entry.x), float(entry.y))
		var row := {
			"id": str(entry.id), "group": "environments", "name": str(entry.name),
			"kind": str(entry.kind), "pos": pos, "radius": float(entry.radius),
			"removed": false, "chart": true, "style": str(entry.get("style", "cinder")),
			"moon": bool(entry.get("moon", false)), "ring": bool(entry.get("ring", false)),
			"team": "", "detail": "",
		}
		row.detail = "%s · %d m" % ["Region" if row.kind == "region" else "World", int(row.radius)]
		row.edited = false
		environments.append(row)
	for id in doc.environments.edits:
		for row in environments:
			if str(row.id) != str(id):
				continue
			_paint_world(row, doc.environments.edits[id])
	var resources: Array = []
	for node in snap.nodes:
		resources.append(_row("resources", node, str(node.kind), bool(removed.resources.has(node.id)), false))
	for entry in doc.resources.add:
		resources.append(_added_resource(entry))
	for id in doc.resources.edits:
		for row in resources:
			if str(row.id) != str(id):
				continue
			_paint_resource(row, doc.resources.edits[id])
	var npcs: Array = []
	for actor in snap.actors:
		npcs.append(_row("npcs", actor, str(actor.team), bool(removed.npcs.has(actor.id)), false))
	for entry in doc.npcs.add:
		npcs.append(_added_npc(entry))
	for id in doc.npcs.edits:
		for row in npcs:
			if str(row.id) != str(id):
				continue
			_paint_npc(row, doc.npcs.edits[id])
	return {
		"environments": environments,
		"resources": resources,
		"npcs": npcs,
		"pocket": snap.pocket,
		"nest": snap.nest,
		"slat": snap.slat,
	}


static func pick_list(rows: Array, query: String, limit: int, focus: String = "all") -> Dictionary:
	var lead: Array = []
	var rest: Array = []
	var needle := query.strip_edges().to_lower()
	var total := 0
	for row in rows:
		if focus == "chart" and not (bool(row.get("edited", false)) or bool(row.get("chart", false))):
			continue
		if focus == "removed" and not bool(row.get("removed", false)):
			continue
		var blob := ("%s %s %s" % [row.get("name", ""), row.get("id", ""), row.get("detail", "")]).to_lower()
		if needle != "" and blob.find(needle) < 0:
			continue
		total += 1
		if bool(row.get("edited", false)) or bool(row.get("chart", false)) or bool(row.get("removed", false)):
			lead.append(row)
		else:
			rest.append(row)
	var cap := 80 if needle != "" else maxi(limit, lead.size())
	var shown: Array = []
	for row in lead:
		if shown.size() >= cap:
			break
		shown.append(row)
	for row in rest:
		if shown.size() >= cap:
			break
		shown.append(row)
	return {"rows": shown, "total": total}


static func base(defs: Dictionary) -> Dictionary:
	if not _base.is_empty() and _base.seed == int(defs.system.seed):
		return _base
	var sim := SectorSim.new(defs)
	sim.seed_value = int(defs.system.seed)
	sim._build_static()
	sim._spawn_factions()
	var planets: Array = []
	for body in sim.planets:
		planets.append({
			"id": str(body.id), "name": str(body.name), "pos": body.pos, "radius": float(body.radius),
			"style": str(body.get("style", "cinder")), "moon": bool(body.get("moon", false)),
			"ring": bool(body.get("ring", false)),
		})
	var nodes: Array = []
	for node in sim.nodes:
		var units := 0
		for key in node.get("loads", {}).keys():
			units += int(node.loads[key])
		nodes.append({
			"id": str(node.id), "name": str(node.name), "kind": str(node.kind), "pos": node.pos,
			"material": str(node.material), "size": float(node.size), "units": maxi(units, 1),
			"class_id": str(node.get("class_id", "skiff")),
		})
	var actors: Array = []
	for actor in sim.actors:
		actors.append({
			"id": str(actor.id), "name": str(actor.name), "pos": actor.pos,
			"class_id": str(actor.class_id), "team": str(actor.team),
		})
	_base = {
		"seed": int(defs.system.seed),
		"planets": planets,
		"nodes": nodes,
		"actors": actors,
		"pocket": sim.pocket_pos,
		"nest": sim.nest_pos,
		"slat": float(defs.system.belt.radius),
	}
	return _base


static func apply(sim) -> void:
	var doc := chart(sim.defs)
	_apply_worlds(sim, doc)
	_apply_nodes(sim, doc)
	_apply_npcs(sim, doc)


static func sanitize(defs: Dictionary, raw: Dictionary) -> Dictionary:
	var doc := blank_chart()
	if raw.is_empty():
		return doc
	var ships: Dictionary = defs.get("ships", {})
	var materials: Dictionary = defs.get("harvest", {}).get("materials", {})
	var taken := {}
	var snap: Dictionary = base(defs)
	for listing in [snap.planets, snap.nodes, snap.actors]:
		for row in listing:
			taken[str(row.id)] = true
	for group in ["environments", "resources", "npcs"]:
		var source: Dictionary = raw.get(group, {})
		var added := {}
		for entry in source.get("add", []):
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var clean: Dictionary = _clean_add(group, entry, ships, materials)
			if clean.is_empty() or added.has(clean.id) or taken.has(clean.id):
				continue
			added[clean.id] = true
			doc[group].add.append(clean)
		for id in source.get("remove", []):
			var key := _id(id)
			if key == "" or added.has(key):
				continue
			if not doc[group].remove.has(key):
				doc[group].remove.append(key)
		var edits: Dictionary = source.get("edits", {})
		if typeof(edits) != TYPE_DICTIONARY:
			continue
		for id in edits:
			var key := _id(id)
			if key == "" or added.has(key) or not taken.has(key) or doc[group].remove.has(key):
				continue
			if typeof(edits[id]) != TYPE_DICTIONARY:
				continue
			var clean: Dictionary = _clean_edit(group, edits[id], materials)
			if not clean.is_empty():
				doc[group].edits[key] = clean
	return doc


static func _apply_worlds(sim, doc: Dictionary) -> void:
	var remove := {}
	for id in doc.environments.remove:
		remove[str(id)] = true
	var next: Array = []
	for body in sim.planets:
		if not remove.has(str(body.id)):
			next.append(body)
	for entry in doc.environments.add:
		if str(entry.kind) != "world":
			continue
		var pos := Vector2(float(entry.x), float(entry.y))
		var found: Dictionary = _find(next, str(entry.id))
		if found.is_empty():
			next.append(_world(entry, pos))
			if not sim.deposits.has(entry.id):
				sim.deposits[entry.id] = 3
		else:
			found.name = str(entry.name)
			found.pos = pos
			found.radius = float(entry.radius)
			found.ring = bool(entry.ring)
			found.moon = bool(entry.moon)
			found.style = str(entry.style)
	if next.is_empty():
		return
	for body in next:
		var edit: Dictionary = doc.environments.edits.get(str(body.id), {})
		if edit.is_empty():
			continue
		if edit.has("name"):
			body.name = str(edit.name)
		if edit.has("x") and edit.has("y"):
			body.pos = Vector2(float(edit.x), float(edit.y))
			body.distance = body.pos.length()
			body.angle = body.pos.angle()
		if edit.has("radius"):
			body.radius = float(edit.radius)
		if edit.has("style"):
			body.style = str(edit.style)
		if edit.has("moon"):
			body.moon = bool(edit.moon)
		if edit.has("ring"):
			body.ring = bool(edit.ring)
	sim.planets = next
	var anchor_id := str(sim.defs.system.pocket.anchor)
	for body in sim.planets:
		if str(body.id) != anchor_id:
			continue
		var pocket: Dictionary = sim.defs.system.pocket
		sim.pocket_pos = body.pos + Vector2.from_angle(float(pocket.angle)) * float(pocket.distance)
	var regions: Array = []
	for entry in doc.environments.add:
		if str(entry.kind) == "region":
			regions.append({
				"id": str(entry.id),
				"name": str(entry.name),
				"pos": Vector2(float(entry.x), float(entry.y)),
				"radius": float(entry.radius),
			})
	sim.chart_regions = regions


static func _world(entry: Dictionary, pos: Vector2) -> Dictionary:
	var style := str(entry.style)
	return {
		"id": str(entry.id),
		"name": str(entry.name),
		"angle": pos.angle(),
		"distance": pos.length(),
		"radius": float(entry.radius),
		"spin": 0.12,
		"ring": bool(entry.ring),
		"moon": bool(entry.moon),
		"junk": false,
		"pos": pos,
		"style": style,
		"chart": true,
		"legal": "unclaimed",
		"protected": false,
		"resource": {"id": "%s_ore" % entry.id, "name": "%s ore" % entry.name, "amount": 3},
		"layers": {
			"orbit": "Charted by the guild. No beacon of its own.",
			"atmosphere": "Whatever the keel can read from this height.",
			"surface": "Marked on the Reach chart. Not a landing ground.",
			"crust": "A shallow seam a drone can test.",
			"biosign": "Nothing the probe will swear to.",
			"ruins": "None on the chart.",
			"legal": "Unclaimed. The guild wrote it onto the chart.",
		},
	}


static func _apply_nodes(sim, doc: Dictionary) -> void:
	var remove := {}
	for id in doc.resources.remove:
		remove[str(id)] = true
	var next: Array = []
	for node in sim.nodes:
		if not remove.has(str(node.id)):
			next.append(node)
	for node in next:
		var edit: Dictionary = doc.resources.edits.get(str(node.id), {})
		if edit.is_empty():
			continue
		if edit.has("name"):
			node.name = str(edit.name)
		if edit.has("x") and edit.has("y"):
			node.pos = Vector2(float(edit.x), float(edit.y))
		if edit.has("size"):
			node.size = float(edit.size)
		if edit.has("material") or edit.has("units"):
			var mat := str(edit.get("material", node.material))
			var units := int(edit.get("units", int(node.get("loads", {}).get(node.material, 1))))
			node.material = mat
			node.loads = {mat: units}
			BodyRender.bake(node)
	sim.nodes = next
	if sim.gather.has("target") and remove.has(str(sim.gather.target)):
		sim.gather.active = false
		sim.gather.target = ""
	var rng := RandomNumberGenerator.new()
	for entry in doc.resources.add:
		var pos := Vector2(float(entry.x), float(entry.y))
		var found: Dictionary = _find(sim.nodes, str(entry.id))
		if not found.is_empty():
			found.pos = pos
			found.name = str(entry.name)
			found.size = float(entry.size)
			found.material = str(entry.material)
			found.loads = {str(entry.material): int(entry.units)}
			if str(entry.kind) == "derelict":
				found.class_id = str(entry.class_id)
			BodyRender.bake(found)
			continue
		rng.seed = str(entry.id).hash()
		var loads := {str(entry.material): int(entry.units)}
		var node: Dictionary = PlasmaHarvest._make(sim, str(entry.id), str(entry.kind), str(entry.name), str(entry.material), loads, pos, rng, float(entry.size))
		node.belt = "chart"
		node.chart = true
		if str(entry.kind) == "derelict":
			node.class_id = str(entry.class_id)
			BodyRender.bake(node)
		sim.nodes.append(node)


static func _apply_npcs(sim, doc: Dictionary) -> void:
	var remove := {}
	for id in doc.npcs.remove:
		remove[str(id)] = true
	var next: Array = []
	for actor in sim.actors:
		if not remove.has(str(actor.id)):
			next.append(actor)
	for actor in next:
		var edit: Dictionary = doc.npcs.edits.get(str(actor.id), {})
		if edit.is_empty():
			continue
		if edit.has("name"):
			actor.name = str(edit.name)
		if edit.has("x") and edit.has("y"):
			var pos := Vector2(float(edit.x), float(edit.y))
			actor.pos = pos
			actor.home = pos
		if edit.has("team"):
			actor.team = str(edit.team)
	sim.actors = next
	for entry in doc.npcs.add:
		var pos := Vector2(float(entry.x), float(entry.y))
		var found: Dictionary = _find(sim.actors, str(entry.id))
		if not found.is_empty():
			found.pos = pos
			found.home = pos
			found.name = str(entry.name)
			found.team = str(entry.team)
			continue
		if not sim.defs.ships.has(entry.class_id):
			continue
		var actor: Dictionary = sim._blank_ship(str(entry.class_id), str(entry.name), str(entry.id), "npc", str(entry.team))
		actor.pos = pos
		actor.home = pos
		actor.rot = pos.angle()
		actor.ai = {"phase": 0.4, "radius": 180.0, "enraged": false}
		actor.chart = true
		sim.actors.append(actor)


static func _clean_add(group: String, entry: Dictionary, ships: Dictionary, materials: Dictionary) -> Dictionary:
	var id := _id(entry.get("id", ""))
	var name := str(entry.get("name", "")).strip_edges().substr(0, 48)
	if id == "" or name == "":
		return {}
	var x := _num(entry.get("x", 0), 0.0, -12000.0, 12000.0)
	var y := _num(entry.get("y", 0), 0.0, -12000.0, 12000.0)
	if is_nan(x) or is_nan(y):
		return {}
	if group == "environments":
		var kind := "region" if str(entry.get("kind", "")) == "region" else "world"
		var radius := _num(entry.get("radius", 90), 90.0, 40.0 if kind == "world" else 80.0, 2400.0)
		var style := str(entry.get("style", "cinder"))
		if style not in STYLES:
			style = "cinder"
		return {
			"id": id, "kind": kind, "name": name, "x": x, "y": y, "radius": radius, "style": style,
			"moon": bool(entry.get("moon", false)) and kind == "world",
			"ring": bool(entry.get("ring", false)) and kind == "world",
		}
	if group == "resources":
		var kind := str(entry.get("kind", "meteor"))
		if kind not in ["meteor", "wreckage", "derelict"]:
			kind = "meteor"
		var material := str(entry.get("material", "iron"))
		if not materials.has(material):
			material = "iron"
		var class_id := str(entry.get("class_id", "skiff"))
		if not ships.has(class_id):
			class_id = "skiff"
		return {
			"id": id, "kind": kind, "name": name, "x": x, "y": y, "material": material,
			"size": _num(entry.get("size", 28), 28.0, 12.0, 80.0),
			"units": int(clampf(_num(entry.get("units", 3), 3.0, 1.0, 12.0), 1, 12)),
			"class_id": class_id,
		}
	var class_id := str(entry.get("class_id", "cutter"))
	if not ships.has(class_id):
		return {}
	var team := str(entry.get("team", "drift"))
	if team not in TEAMS:
		team = "drift"
	return {"id": id, "name": name, "x": x, "y": y, "class_id": class_id, "team": team}


static func _clean_edit(group: String, entry: Dictionary, materials: Dictionary) -> Dictionary:
	var clean := {}
	var name := str(entry.get("name", "")).strip_edges().substr(0, 48)
	if name != "":
		clean.name = name
	if entry.has("x") and entry.has("y"):
		var x := _num(entry.x, NAN, -12000.0, 12000.0)
		var y := _num(entry.y, NAN, -12000.0, 12000.0)
		if not is_nan(x) and not is_nan(y):
			clean.x = x
			clean.y = y
	if group == "environments":
		if entry.has("radius"):
			clean.radius = _num(entry.radius, 90.0, 40.0, 2400.0)
		var style := str(entry.get("style", ""))
		if style in STYLES:
			clean.style = style
		if entry.has("moon"):
			clean.moon = bool(entry.moon)
		if entry.has("ring"):
			clean.ring = bool(entry.ring)
	elif group == "resources":
		var material := str(entry.get("material", ""))
		if materials.has(material):
			clean.material = material
		if entry.has("size"):
			clean.size = _num(entry.size, 28.0, 12.0, 80.0)
		if entry.has("units"):
			clean.units = int(clampf(_num(entry.units, 3.0, 1.0, 12.0), 1, 12))
	else:
		var team := str(entry.get("team", ""))
		if team in TEAMS:
			clean.team = team
	return clean


static func _worlds_left(defs: Dictionary, doc: Dictionary) -> int:
	var remove := {}
	for id in doc.environments.remove:
		remove[str(id)] = true
	var count := 0
	for body in defs.system.planets:
		if not remove.has(str(body.id)):
			count += 1
	for entry in doc.environments.add:
		if str(entry.kind) == "world":
			count += 1
	return count


static func _row(group: String, source: Dictionary, kind: String, removed: bool, chart: bool) -> Dictionary:
	var radius := float(source.get("radius", source.get("size", 18)))
	return {
		"id": str(source.id), "group": group, "name": str(source.name), "kind": kind,
		"pos": source.pos, "radius": radius, "removed": removed, "chart": chart,
		"style": str(source.get("style", "")), "moon": bool(source.get("moon", false)),
		"ring": bool(source.get("ring", false)),
		"team": str(source.get("team", "")),
		"material": str(source.get("material", "")),
		"units": int(source.get("units", 0)),
		"class_id": str(source.get("class_id", "")),
		"size": float(source.get("size", radius)),
		"edited": false,
		"detail": "%s · %d m" % [kind, int(radius)],
	}


static func _paint_world(row: Dictionary, edit: Dictionary) -> void:
	row.edited = true
	if edit.has("name"):
		row.name = str(edit.name)
	if edit.has("x"):
		row.pos = Vector2(float(edit.x), float(edit.y))
	if edit.has("radius"):
		row.radius = float(edit.radius)
	if edit.has("style"):
		row.style = str(edit.style)
	if edit.has("moon"):
		row.moon = bool(edit.moon)
	if edit.has("ring"):
		row.ring = bool(edit.ring)
	row.detail = "%s · %d m" % [row.kind, int(row.radius)]


static func _paint_resource(row: Dictionary, edit: Dictionary) -> void:
	row.edited = true
	if edit.has("name"):
		row.name = str(edit.name)
	if edit.has("x"):
		row.pos = Vector2(float(edit.x), float(edit.y))
	if edit.has("material"):
		row.material = str(edit.material)
		row.style = str(edit.material)
	if edit.has("units"):
		row.units = int(edit.units)
	if edit.has("size"):
		row.radius = float(edit.size)
		row.size = float(edit.size)
	row.detail = "%s · %s ×%d" % [row.kind, row.material if row.material != "" else row.style, int(row.units)]


static func _paint_npc(row: Dictionary, edit: Dictionary) -> void:
	row.edited = true
	if edit.has("name"):
		row.name = str(edit.name)
	if edit.has("x"):
		row.pos = Vector2(float(edit.x), float(edit.y))
	if edit.has("team"):
		row.team = str(edit.team)
		row.kind = str(edit.team)
	if edit.has("class_id"):
		row.style = str(edit.class_id)
		row.class_id = str(edit.class_id)
	row.detail = "%s · %s" % [row.class_id if row.class_id != "" else row.style, row.kind]


static func _added_resource(entry: Dictionary) -> Dictionary:
	return {
		"id": str(entry.id), "group": "resources", "name": str(entry.name), "kind": str(entry.kind),
		"pos": Vector2(float(entry.x), float(entry.y)), "radius": float(entry.size),
		"removed": false, "chart": true, "style": str(entry.material), "moon": false, "ring": false,
		"team": str(entry.class_id), "material": str(entry.material), "units": int(entry.units),
		"class_id": str(entry.class_id), "size": float(entry.size), "edited": false,
		"detail": "%s · %s ×%d" % [entry.kind, entry.material, int(entry.units)],
	}


static func _added_npc(entry: Dictionary) -> Dictionary:
	return {
		"id": str(entry.id), "group": "npcs", "name": str(entry.name), "kind": str(entry.team),
		"pos": Vector2(float(entry.x), float(entry.y)), "radius": 18.0,
		"removed": false, "chart": true, "style": str(entry.class_id), "moon": false, "ring": false,
		"team": str(entry.team), "material": "", "units": 0, "class_id": str(entry.class_id),
		"size": 18.0, "edited": false, "detail": "%s · %s" % [entry.class_id, entry.team],
	}


static func _find(rows: Array, id: String) -> Dictionary:
	for row in rows:
		if str(row.id) == id:
			return row
	return {}


static func _id(value) -> String:
	var raw := str(value).strip_edges().to_lower()
	var out := ""
	for i in raw.length():
		var ch := raw.substr(i, 1)
		var code := ch.unicode_at(0)
		var ok := (code >= 97 and code <= 122) or (code >= 48 and code <= 57) or ch == "_" or ch == ":" or ch == "-"
		if ok:
			out += ch
	return out.substr(0, 48)


static func _email(value: String) -> String:
	return value.strip_edges().to_lower()


static func _email_ok(mail: String) -> bool:
	if mail.length() < 6 or mail.length() > 254 or mail.find(" ") != -1:
		return false
	var at := mail.find("@")
	var dot := mail.rfind(".")
	return at > 0 and dot > at + 1 and dot < mail.length() - 1


static func _num(value, fallback: float, lo: float, hi: float) -> float:
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return fallback
	return clampf(float(value), lo, hi)


static func _path(name: String) -> String:
	var base := root
	if not base.ends_with("/"):
		base += "/"
	return base + name


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


static func _write(path: String, data: Dictionary) -> bool:
	var folder := path.get_base_dir()
	if folder != "user://" and folder != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true
