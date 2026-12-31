extends RefCounted
## Keep a pin in landing-relative coordinates. Render cells and their contents
## may be released while the player walks to another part of the planet.
const PAGE := 5
const MAX_STOPS := 5
var route := []
var planning := false
var detour := false
var draft := []
var pin := {}
var tracking := ""
var signals := []
var page := 0
var _best := []
var _length := 0.


func home(run) -> Dictionary:
	return {"name":"Jumper","kind":"home","at":run.bay.RAMP}


func mark(run, entry: Dictionary) -> Dictionary:
	var title: String = entry.kind.capitalize()
	var kind: String = entry.kind
	if entry.has("resource"):
		title = entry.resource.name+("  /  case" if entry.kind=="cache" else "")
		if run.remaining(entry.resource.id)==0:
			title += "  /  empty"
	if entry.guarded:
		kind = "guard"
	var item := {"name":title,"kind":kind,"at":entry.pos-run.base,"tile":entry.tile}
	if entry.has("resource"):
		item.material = entry.resource.id
	return item


func delta(run, item: Dictionary) -> Vector2:
	return item.at+run.base-run.pos


func open(run) -> void:
	planning = false
	draft.clear()
	signals.clear()
	page = 0
	for entry in run.signals():
		if not entry.done:
			signals.append(mark(run,entry))
	signals.sort_custom(func(a,b): return delta(run,a).length_squared()<delta(run,b).length_squared())


func toggle_stop(item: Dictionary) -> void:
	if draft.has(item):
		draft.erase(item)
	elif draft.size()<MAX_STOPS:
		draft.append(item)


func start_route(run) -> void:
	if draft.is_empty():
		return
	var stops := draft.duplicate()
	select({})
	route = stops
	route.append(home(run))


# At most 5! orders. Include the return leg, preserving ties and manual order.
func distance(run, stops: Array) -> float:
	var last: Vector2 = run.pos-run.base
	var metres := 0.
	for stop in stops:
		metres += last.distance_to(stop.at)
		last = stop.at
	return metres+last.distance_to(run.bay.RAMP)


func optimize(run, start := 0) -> void:
	if not planning or draft.size()<2:
		return
	if start==0:
		_best = draft.duplicate()
		_length = distance(run,draft)
	if start==draft.size()-1:
		var metres := distance(run,draft)
		if metres<_length-.001:
			_best = draft.duplicate()
			_length = metres
		return
	for i in range(start,draft.size()):
		var original = draft[start]
		draft[start] = draft[i]
		draft[i] = original
		optimize(run,start+1)
		draft[i] = draft[start]
		draft[start] = original
	if start==0:
		draft = _best


func select(item: Dictionary) -> void:
	detour = false
	planning = false
	draft.clear()
	route.clear()
	tracking = ""
	pin = item


# Recover a marked trophy before tracking another hunter. Deposits and
# live hunters are local, but dropped trophies persist across terrain changes.
func source(run, id: String, hunt_tile = null) -> Dictionary:
	if run.remaining(id)==0:
		return {}
	var best := INF
	var found := {}
	if id==run.Atlas.EXTRAS[run.site][1].id:
		for entry in run.caches.values():
			var distance: float = entry.pos.distance_squared_to(run.pos)
			if distance<best:
				best = distance
				found = mark(run,entry)
		if not found.is_empty():
			return found
		for unit in run.units:
			if not unit.has("species"):
				continue
			var distance: float = unit.pos.distance_squared_to(run.pos)
			if distance<best or unit.tile==hunt_tile:
				best = distance
				found = {"name":unit.species.hunter,"kind":"guard","at":unit.pos-run.base,
					"hunt":unit.tile,"material":id}
				if unit.tile==hunt_tile:
					break
	else:
		for entry in run.signals():
			if entry.done or entry.get("resource",{}).get("id","")!=id:
				continue
			var distance: float = entry.pos.distance_squared_to(run.pos)
			if distance<best:
				best = distance
				found = mark(run,entry)
	return found


func track(run, id: String) -> bool:
	var target := source(run,id)
	if target.is_empty():
		return false
	select(target)
	tracking = id
	return true


func objective(run) -> Dictionary:
	if detour:
		if not run.bay.accessible(run):
			return home(run)
		detour = false
	while not route.is_empty():
		var stop: Dictionary = route.front()
		if stop.kind=="home":
			if not run.bay.accessible(run):
				return stop
		elif not run.mapped.has(stop.tile):
			if stop.has("material") and run.remaining(stop.material)>0 and (run.bay.pack_size(run)>=run.bay.capacity() or run.samples>=run.room):
				return home(run)
			return stop
		route.pop_front()
	if tracking!="":
		if run.remaining(tracking)==0:
			select({})
		elif run.bay.pack_size(run)>=run.bay.capacity() or run.samples>=run.room:
			return home(run)
		elif pin.has("hunt") or run.mapped.has(pin.tile):
			pin = source(run,tracking,pin.get("hunt"))
			if pin.is_empty():
				tracking = ""

	if not pin.is_empty():
		if pin.has("tile") and run.mapped.has(pin.tile):
			pin = {}
		elif pin.kind=="home" and run.bay.accessible(run):
			pin = {}
		else:
			return pin
	if run.bay.pack_size(run)>=run.bay.capacity() or run.samples>=run.room:
		return home(run)
	var best := INF
	var next := {}
	for entry in run.signals():
		if entry.done or entry.guarded or (entry.has("resource") and run.remaining(entry.resource.id)==0):
			continue
		var d: float = entry.pos.distance_squared_to(run.pos)
		if d<best:
			best = d
			next = entry
	return home(run) if next.is_empty() else mark(run,next)
