extends RefCounted

## A dry run for this visit. The foundry remains the only path to fabrication.
var ids: Array[String] = []
var bill := {}
var model := {}


func reason(sim, recipes: Dictionary, id: String) -> String:
	if id in model.modules:
		return "Fitted"
	if id in recipes:
		if not PlasmaHarvest.unlocked(sim,recipes[id]):
			return "Locked"
	elif id not in sim.player.yard:
		return "Unavailable"
	if sim.defs.modules[id].slot not in Fit.free_slots(sim.defs,model):
		return "Slot full"
	if not Fit.can_fit(sim.defs,model,id):
		return "Low power"
	return ""


func refresh(sim, recipes: Dictionary) -> void:
	model = sim.player.duplicate()
	model.modules = sim.player.modules.duplicate()
	var cost := {}
	var seconds := 0.
	for id in ids.duplicate():
		if not reason(sim,recipes,id).is_empty():
			ids.erase(id)
			continue
		model.modules.append(id)
		if id in recipes and not (sim.works.active and sim.works.kind=="module" and sim.works.id==recipes[id].id):
			var recipe: Dictionary = recipes[id]
			seconds += float(recipe.get("seconds",0.))
			for key in recipe.cost:
				cost[key] = int(cost.get(key,0))+int(recipe.cost[key])
	# Reserve shared intermediates once, then expand only the missing units.
	bill = PlasmaHarvest.plan(sim,{"cost":cost,"seconds":seconds})


func toggle(sim,recipes: Dictionary,id: String) -> void:
	refresh(sim,recipes)
	if id in ids:
		ids.erase(id)
	elif reason(sim,recipes,id).is_empty():
		ids.append(id)
	refresh(sim,recipes)
