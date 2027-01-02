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
const FILTERS := ["All sites","Samples","New types","Utilities"]
var filter_index := 0
var page := 0
const SCALES := [64,32,96]
var scale_index := 0
var north_up := false
var placing := false
var saved := []
var history := []
var note := ""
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
	placing = false
	history.clear()
	note = ""
	planning = false
	draft.clear()
	filter_index = 0
	_refresh(run)


func matches(run, entry: Dictionary) -> bool:
	match filter_index:
		1: return entry.has("resource") and run.remaining(entry.resource.id)>0
		2: return not run.field_types.has(entry.kind)
		3: return entry.kind in ["relay","ruin","vent"]
	return true


func cycle_filter(run) -> void:
	filter_index = (filter_index+1)%FILTERS.size()
	_refresh(run)
	note = "%s   /   %d signals" % [FILTERS[filter_index],signals.size()]


func _refresh(run) -> void:
	page = 0
	signals.clear()
	page = 0
	for entry in run.signals():
		if not entry.done and matches(run,entry):
			signals.append(mark(run,entry))
	signals.sort_custom(func(a,b): return delta(run,a).length_squared()<delta(run,b).length_squared())


# Tile tokens outlive streamed terrain. Display labels and guard flags can change.
func stop_index(stops: Array, item: Dictionary) -> int:
	if not item.has("tile"):
		return -1
	for i in stops.size():
		var tile = stops[i].get("tile")
		if typeof(tile)==typeof(item.tile) and tile==item.tile:
			return i
	return -1


func begin(run) -> void:
	if filter_index:
		filter_index = 0
		_refresh(run)
	planning = true
	placing = false
	history.clear()
	note = ""
	draft = _pending(run,route)


func _pending(run, stops: Array) -> Array:
	var result := []
	for stop in stops:
		if stop.has("tile") and not run.mapped.has(stop.tile):
			var index := stop_index(signals,stop)
			result.append(signals[index] if index>=0 else stop)
	return result


func remember() -> void:
	history.append(draft.duplicate())
	if history.size()>24:
		history.pop_front()
	note = ""


func undo() -> void:
	if not history.is_empty():
		draft = history.pop_back()
		note = "Last edit undone"


func toggle_stop(item: Dictionary) -> void:
	var index := stop_index(draft,item)
	if index>=0:
		remember()
		draft.remove_at(index)
	elif draft.size()<MAX_STOPS:
		remember()
		draft.append(item)
	else:
		note = "Five stops max  /  Remove one first"


func shorten(run) -> void:
	if draft.size()<2:
		return
	var before := distance(run,draft)
	var original := draft.duplicate()
	optimize(run)
	var gain := before-distance(run,draft)
	if gain>.001:
		draft = original
		remember()
		draft = _best
		note = "Shorter by %.1f m" % gain
	else:
		note = "Already shortest"


func skip_stop(run) -> void:
	objective(run)
	if route.size()>1:
		var skipped: Dictionary = route.pop_front()
		note = "Skipped  /  "+skipped.name


func free_space(run) -> int:
	return maxi(0,mini(run.room-run.samples,run.bay.capacity()-run.bay.pack_size(run)))


# Choose a full bag by added round-trip distance, accounting for the flight home.
# The existing five-stop optimizer then finds the best order for those sites.
func _haul(run, space: int) -> Array:
	var stops := []
	var reserved := {}
	while stops.size()<mini(space,MAX_STOPS):
		var best := INF
		var next := []
		var material := ""
		for item in signals:
			if not item.has("material") or item.kind=="guard" or stop_index(stops,item)>=0:
				continue
			if run.remaining(item.material)<=reserved.get(item.material,0):
				continue
			for i in stops.size()+1:
				var option := stops.duplicate()
				option.insert(i,item)
				var metres := distance(run,option)
				if metres<best:
					best = metres
					next = option
					material = item.material
		if next.is_empty():
			break
		stops = next
		reserved[material] = reserved.get(material,0)+1
	return stops


func suggest(run, harvest: bool) -> void:
	if not planning:
		return
	var space := free_space(run)
	var stops := _haul(run,space) if harvest else []
	if not harvest:
		var seen: Dictionary = run.field_types.duplicate()
		for item in signals:
			if seen.size()>=run.SURVEY_GOAL:
				break
			if item.kind=="guard" or seen.has(item.kind):
				continue
			if item.has("material") and run.remaining(item.material)>0:
				if space<=0:
					continue
				space -= 1
			seen[item.kind] = true
			stops.append(item)
	if stops.is_empty():
		note = "No eligible sites nearby"
		if harvest and space==0:
			note = "No cargo space"
		elif not harvest and run.survey_paid:
			note = "Survey already complete"
		return
	remember()
	draft = stops
	optimize(run)
	note = ("Harvest  /  %d samples" if harvest else "Survey  /  %d new types") % draft.size()


func save_route() -> void:
	if planning and not draft.is_empty():
		saved = draft.duplicate(true)
		note = "Saved for this landing"


func load_route(run) -> void:
	var stops := _pending(run,saved)
	if stops.is_empty():
		note = "No saved stops left"
		return
	if not planning:
		begin(run)
	remember()
	draft = stops
	note = "Restored  /  %d stops" % draft.size()


func place(run, offset: Vector2) -> void:
	if not placing or not offset.is_finite() or offset.length()>SCALES[scale_index]+.01:
		return
	if offset.length()<=2.:
		note = "Tap farther than 2 m away"
		return
	select({"name":"Field pin","kind":"pin","at":run.pos-run.base+offset})
	note = "Field pin set"


func threat(run) -> void:
	var best := INF
	var target := {}
	for u in run.units:
		var d: float = run.pos.distance_to(u.pos)
		if u.hp>0 and d<=SCALES[scale_index] and d<best:
			best = d
			target = u
	if target.is_empty():
		note = "No hostiles in range"
		return
	var title: String = target.species.hunter if target.has("species") else "Ruin guard"
	select({"name":title,"kind":"guard","enemy":target.id,"at":target.pos-run.base})
	note = "Tracking  /  "+title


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
	placing = false
	history.clear()
	note = ""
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

	if pin.has("enemy"):
		for unit in run.units:
			if unit.id==pin.enemy and unit.hp>0:
				pin.at = unit.pos-run.base
				return pin
		pin = {}
	if pin.get("kind")=="pin" and delta(run,pin).length()<=2.:
		pin = {}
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
