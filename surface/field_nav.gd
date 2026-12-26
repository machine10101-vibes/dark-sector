extends RefCounted
## Keep a pin in landing-relative coordinates. Render cells and their contents
## may be released while the player walks to another part of the planet.
const PAGE := 5
var pin := {}
var signals := []
var page := 0


func home(run) -> Dictionary:
	return {"name":"Jumper","kind":"home","at":run.bay.RAMP}


func mark(run, entry: Dictionary) -> Dictionary:
	var title: String = entry.kind.capitalize()
	var kind: String = entry.kind
	if entry.has("resource"):
		title = entry.resource.name
		if run.remaining(entry.resource.id)==0:
			title += "  /  empty"
	if entry.guarded:
		kind = "guard"
	return {"name":title,"kind":kind,"at":entry.pos-run.base,"tile":entry.tile}


func delta(run, item: Dictionary) -> Vector2:
	return item.at+run.base-run.pos


func open(run) -> void:
	signals.clear()
	page = 0
	for entry in run.regions.values()+run.outcrops.values():
		if not entry.done:
			signals.append(mark(run,entry))
	signals.sort_custom(func(a,b): return delta(run,a).length_squared()<delta(run,b).length_squared())


func objective(run) -> Dictionary:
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
	for entry in run.regions.values()+run.outcrops.values():
		if entry.done or entry.guarded:
			continue
		var d: float = entry.pos.distance_squared_to(run.pos)
		if d<best:
			best = d
			next = entry
	return home(run) if next.is_empty() else mark(run,next)
