class_name CraftOrders
extends RefCounted

const MINING_TRIPS := 3
const LAYERS = ["orbit", "atmosphere", "surface", "crust", "biosign", "ruins", "legal"]


static func hold_blocked(sim, def_id: String) -> bool:
	return def_id in ["prospector","harvest_drone","salvage_tender"] and Fit.cargo_used(sim.player) >= Fit.stats(sim.defs,sim.player).cargo_cap


## Check the actual route again at launch. A worker may have claimed it
## between the last roster refresh and the player pressing Launch.
static func work_order(sim, craft: Dictionary) -> Dictionary:
	var target
	var reach := one_way_range(craft)
	match craft.def_id:
		"salvage_tender":
			target = _nearest_wreck(sim)
			if target==null:
				return {"block":"No wreck","hint":"No unassigned wrecks"}
			reach *= 1.4
		"harvest_drone":
			target = _next_harvest_target(sim)
			if target==null:
				return {"block":"No seam","hint":"Survey a world with ore first"}
		"prospector":
			target = _nearest_meteor(sim,craft)
			if target.is_empty():
				return {"block":"No rock","hint":"No free meteor within %d m" % floori(reach)}
		_:
			return {}
	var gap: float = sim.player.pos.distance_to(target.pos)
	if gap>reach:
		return {"block":"Too far","hint":"Move %d m closer to %s" % [ceili(gap-reach),target.name]}
	return {"target":target,"hint":"%s  /  %d m" % [target.name,roundi(gap)]}


static func launch(sim, def_id: String, uid := "") -> String:
	var craft = _first_docked(sim, def_id, uid)
	if craft == null and uid != "":
		return "That craft is not docked."
	if craft == null:
		var any = _any_of(sim, def_id)
		if any == null:
			return "This keel has no %s." % _pretty(def_id)
		if str(any.state) == "lost":
			return "%s lost. Check the shipyard for a rebuild plan." % any.name
		return "%s is already out." % any.name
	if hold_blocked(sim,def_id):
		return "Hold full. Make cargo space before launch."
	match def_id:
		"survey_probe":
			var planet = _next_scan_target(sim)
			if planet == null:
				return "No world left to put a probe on."
			_depart(sim, craft, str(planet.id))
			sim.say("%s away for %s." % [craft.name, planet.name])
			sim.sfx("launch")
			return ""
		"harvest_drone", "salvage_tender", "prospector":
			var task := work_order(sim,craft)
			if task.has("block"):
				return task.hint
			_depart(sim,craft,str(task.target.id))
			sim.say("%s away for %s." % [craft.name,task.target.name])
			sim.sfx("launch")
			return ""
		"fighter":
			if not Wing.ready(craft):
				return "%s is rearming. %d s." % [craft.name, int(ceil(float(craft.get("rearm", 0.0))))]
			if str(sim.wing.order) == "recall":
				sim.wing.order = "escort"
			Wing.launch(sim, craft)
			sim.say("Fighter clear of the throat.")
			sim.sfx("launch")
			return ""
		"picket", "maul", "mender":
			if not Wing.ready(craft):
				return "%s is rearming. %d s." % [craft.name, int(ceil(float(craft.get("rearm", 0.0))))]
			if str(sim.wing.order) == "recall":
				sim.wing.order = "escort"
			Wing.launch(sim, craft)
			sim.say("%s clear of the throat." % craft.name)
			sim.sfx("launch")
			return ""
		"away_shuttle":
			_depart(sim, craft, "hollow_latch")
			sim.say("Shuttle away to walk Hollow Latch.")
			sim.sfx("launch")
			return ""
		"pathfinder":
			var open = _open_dossier(sim)
			if open != null:
				_depart(sim, craft, str(open.id))
				sim.say("Pathfinder away for %s." % open.name)
				sim.sfx("launch")
				return ""
			var rich := _richest_meteor(sim)
			if rich.is_empty():
				return "The belts are husks. Nothing for a pathfinder to mark."
			_depart(sim, craft, str(rich.id))
			sim.say("Pathfinder away to mark %s." % rich.name)
			sim.sfx("launch")
			return ""
	return "That craft has no order on the board."


static func send(sim, def_id: String, target_id: String) -> String:
	var craft = _first_docked(sim, def_id)
	if craft == null:
		var any = _any_of(sim, def_id)
		if any == null:
			return "This keel has no %s." % _pretty(def_id)
		if str(any.state) == "lost":
			return "%s is a write-off." % any.name
		return "%s is already out." % any.name
	if hold_blocked(sim,def_id):
		return "Hold full. Make cargo space before launch."
	if def_id == "harvest_drone":
		var seam = sim.planet(target_id)
		if seam == null:
			return "No world by that name."
		if not sim.dossier_complete(target_id):
			return "No surveyed seam. Read a dossier before you drop the drone."
		if int(sim.deposits.get(target_id, 0)) <= 0:
			return "That seam is spent."
		if sim.player.pos.distance_to(seam.pos) > one_way_range(craft):
			return "Harvester stays in the neighborhood. Bring the keel closer to %s." % seam.name
	elif def_id == "salvage_tender":
		var wreck = sim.wreck_by_id(target_id)
		if wreck == null or bool(wreck.stripped):
			return "No wreck rights left on that hulk."
		if _claimed_wreck(sim,target_id):
			return "Another tender is already assigned to this wreck."
		if sim.player.pos.distance_to(wreck.pos) > one_way_range(craft) * 1.4:
			return "Tender wants the wreck closer. The keel has to do the crossing."
	elif def_id == "survey_probe":
		if sim.planet(target_id) == null:
			return "No world by that name."
	_depart(sim, craft, target_id)
	sim.sfx("launch")
	return ""


## A mission belongs to the assigned hull. Orders never take a busy craft
## away from its pilot. A returning craft can still cancel its next launch.
static func assigned(sim, kind: String) -> Array:
	var result := []
	for item in sim.craft:
		if item.state not in ["docked","lost"] and item.get("mission",{}).get("kind")==kind:
			result.append(item)
	return result


static func stop_mission(sim, kind: String) -> void:
	for item in assigned(sim,kind):
		recall(sim,item.uid)


static func _survey_target(sim, item: Dictionary):
	var world = _open_dossier(sim)
	if world==null or sim.player.pos.distance_to(world.pos)>one_way_range(item):
		return null
	return world


static func sweep(sim) -> int:
	if not sim.player.alive or not assigned(sim,"survey").is_empty():
		return 0
	var sent := 0
	for item in sim.craft:
		if item.def_id not in ["survey_probe","pathfinder"] or item.state!="docked":
			continue
		var world = _survey_target(sim,item)
		if world==null:
			continue
		_depart(sim,item,world.id)
		item.mission = {"kind":"survey"}
		sent += 1
	if sent>0:
		sim.sfx("launch")
		sim.say("Survey sweep started with %d craft." % sent)
	return sent


static func survey_status(sim) -> Dictionary:
	var active := assigned(sim,"survey")
	if not active.is_empty():
		var first: Dictionary = active[0]
		var hint := "%d out   /   %s   /   %d of %d layers" % [active.size(),str(first.target).capitalize(),first.layers_done,LAYERS.size()]
		return {"label":"Recall sweep","hint":hint,"action":"stop"}
	if _open_dossier(sim)==null:
		return {"label":"Survey sweep","hint":"No unassigned worlds left to scan.","action":""}
	var docked := false
	for item in sim.craft:
		if item.def_id in ["survey_probe","pathfinder"] and item.state=="docked":
			docked = true
			if _survey_target(sim,item)!=null:
				return {"label":"Start sweep","hint":"Send probes to different worlds.","action":"start"}
	return {"label":"Survey sweep","hint":"Move closer to an unscanned world." if docked else "Dock a probe or Pathfinder.","action":""}


static func _mine_block(sim, drone, world) -> String:
	if world==null or not sim.dossier_complete(world.id):
		return "Complete the survey first."
	if sim.deposits.get(world.id,0)<=0:
		return "Seam depleted."
	if sim.player.pos.distance_to(world.pos)>one_way_range(drone):
		return "Move closer to "+world.name+"."
	if Fit.cargo_used(sim.player)>=Fit.stats(sim.defs,sim.player).cargo_cap:
		return "Make room in the cargo hold."
	return ""


static func mining_status(sim) -> Dictionary:
	var active := assigned(sim,"mine")
	if not active.is_empty():
		var item: Dictionary = active[0]
		var progress := "%s   /   Trip %d of %d" % [str(item.target).capitalize(),item.mission.trip,MINING_TRIPS]
		return {"label":"Recall drone","hint":progress,"action":"stop"}
	var drone = _first_docked(sim,"harvest_drone")
	if drone==null:
		return {"label":"Mine ×3","hint":"Dock a harvest drone.","action":""}
	var world = sim.planet(sim.focus.id) if sim.focus.get("kind")=="planet" else _next_harvest_target(sim)
	var blocked := _mine_block(sim,drone,world)
	if blocked!="":
		return {"label":"Mine ×3","hint":blocked,"action":""}
	var hint := "%s   /   %d in seam" % [world.resource.name,sim.deposits[world.id]]
	if world.protected:
		hint = "Protected! Each cut raises heat."
	return {"label":"Mine "+world.name+" ×3","hint":hint,"action":world.id,"risk":world.protected}


static func mine(sim, world_id: String) -> bool:
	if not sim.player.alive or world_id=="" or world_id=="stop" or mining_status(sim).action!=world_id:
		return false
	var drone = _first_docked(sim,"harvest_drone")
	_depart(sim,drone,world_id)
	drone.mission = {"kind":"mine","trip":1}
	sim.say("Mining run started at "+sim.planet(world_id).name+".")
	sim.sfx("launch")
	return true


static func _continue_mission(sim, craft: Dictionary, mission: Dictionary, target: String) -> bool:
	if mission.is_empty() or not sim.player.alive:
		return false
	if mission.kind=="survey" and craft.def_id in ["survey_probe","pathfinder"] and sim.dossier_complete(target):
		var world = _survey_target(sim,craft)
		if world==null:
			return false
		_depart(sim,craft,world.id)
	elif mission.kind=="mine" and craft.def_id=="harvest_drone" and int(mission.trip)<MINING_TRIPS:
		var blocked := _mine_block(sim,craft,sim.planet(target))
		if blocked!="":
			sim.say("Mining run ended. "+blocked)
			return false
		_depart(sim,craft,target)
		mission.trip = int(mission.trip)+1
	else:
		return false
	craft.mission = mission
	sim.sfx("launch")
	return true


static func recall(sim, uid: String) -> void:
	for craft in sim.craft:
		if craft.uid == uid and craft.state == "docked" and craft.get("sortie",false):
			craft.sortie = false
			sim.say("%s will stay docked after repairs." % craft.name)
			return
		if str(craft.uid) == uid and str(craft.state) != "docked" and str(craft.state) != "lost":
			craft.erase("mission")
			if craft.state=="returning":
				sim.say("%s is coming home. No further trips." % craft.name)
				craft.sortie = false
				return
			var errand := _errand(str(craft.def_id))
			var finished := " The job is already done." if bool(craft.did_job) else " It had not finished."
			craft.state = "returning"
			craft.sortie = false
			sim.say("%s recalled off %s.%s" % [craft.name, errand, finished])
			return


static func step(sim, craft, dt: float) -> void:
	if str(craft.state) == "docked":
		Wing.rack(sim, craft, dt)
		return
	if str(craft.state) == "lost":
		return
	craft.fire_cd = maxf(0.0, float(craft.fire_cd) - dt)
	craft.battery = maxf(0.0, float(craft.battery) - float(craft.drain) * dt)
	if float(craft.battery) <= 8.0 and str(craft.state) != "returning":
		craft.erase("mission")
		craft.state = "returning"
		sim.say("%s is short on battery and turning for the keel." % craft.name)
	match str(craft.def_id):
		"survey_probe":
			_step_probe(sim, craft, dt)
		"harvest_drone":
			_step_harvest(sim, craft, dt)
		"salvage_tender":
			_step_tender(sim, craft, dt)
		"away_shuttle":
			_step_shuttle(sim, craft, dt)
		"fighter", "picket", "maul", "mender":
			Wing.step(sim, craft, dt)
		"pathfinder":
			_step_pathfinder(sim, craft, dt)
		"prospector":
			_step_prospector(sim, craft, dt)
	var moving := float(craft.vel.length()) > 18.0 and str(craft.state) != "docked"
	craft.thrusting = moving
	sim._pose(craft, dt, float(craft.get("yaw", 0.0)), 0.0, moving, false)
	if float(craft.hp) <= 0.0 and str(craft.state) != "lost":
		craft.state = "lost"
		craft.hp = 0.0
		sim.say("%s lost. Write it off the board." % craft.name)
		sim.sfx("destroyed")


static func one_way_range(craft) -> float:
	var drain = float(craft.drain)
	if drain <= 0.01:
		return 99999.0
	var burn = float(craft.max_battery) * 0.42
	return burn / drain * float(craft.speed)


static func _step_probe(sim, craft, dt: float) -> void:
	var planet = sim.planet(str(craft.target))
	if planet == null:
		craft.state = "returning"
	if str(craft.state) == "outbound":
		var dist = _fly_toward(craft, _orbit_point(planet, craft.pos), dt, float(craft.speed))
		if dist < 28.0:
			craft.state = "working"
			craft.work = 0.0
			if sim.dossier_complete(str(planet.id)):
				craft.work = 100.0
	elif str(craft.state) == "working":
		_fly_toward(craft, _orbit_point(planet, sim.player.pos), dt, float(craft.speed) * 0.35)
		if sim.dossier_complete(str(planet.id)) and float(craft.work) >= 100.0:
			craft.state = "returning"
			sim.say("Survey of %s still holds." % planet.name)
			return
		craft.work = float(craft.work) + dt
		var step_time = float(craft.work_step)
		var should = int(float(craft.work) / step_time)
		while int(craft.layers_done) < should and int(craft.layers_done) < LAYERS.size():
			var layer_name: String = LAYERS[int(craft.layers_done)]
			var fresh: bool = sim.reveal_layer(str(planet.id), layer_name)
			craft.layers_done = int(craft.layers_done) + 1
			if fresh:
				sim.say("%s — %s." % [planet.name, layer_name])
		if int(craft.layers_done) >= LAYERS.size():
			craft.did_job = true
			craft.state = "returning"
			sim.say("Dossier sealed: %s." % planet.name)
			sim.sfx("scan_done")
	elif str(craft.state) == "returning":
		_return_home(sim, craft, dt)


static func _step_harvest(sim, craft, dt: float) -> void:
	var planet = sim.planet(str(craft.target))
	if planet == null:
		craft.state = "returning"
		_return_home(sim, craft, dt)
		return
	if str(craft.state) == "outbound":
		var dist = _fly_toward(craft, _orbit_point(planet, craft.pos), dt, float(craft.speed))
		if dist < 30.0:
			craft.state = "working"
			craft.work = 0.0
	elif str(craft.state) == "working":
		_fly_toward(craft, _orbit_point(planet, craft.pos), dt, float(craft.speed) * 0.25)
		craft.work = float(craft.work) + dt
		if float(craft.work) >= float(craft.work_step) and not bool(craft.did_job):
			craft.did_job = true
			var result = str(sim.try_extract(str(planet.id)))
			if result!="ok":
				craft.did_job = false
				craft.erase("mission")
			if result == "full":
				sim.say("Hold is full. The drone is coming home empty.")
			elif result == "empty":
				sim.say("%s's seam is worked out." % planet.name)
			craft.state = "returning"
	elif str(craft.state) == "returning":
		_return_home(sim, craft, dt)


static func _step_tender(sim, craft, dt: float) -> void:
	var wreck = sim.wreck_by_id(str(craft.target))
	if wreck == null or wreck.stripped:
		craft.state = "returning"
		_return_home(sim, craft, dt)
		return
	if str(craft.state) == "outbound":
		var dist = _fly_toward(craft, wreck.pos, dt, float(craft.speed))
		if dist < 28.0:
			craft.state = "working"
			craft.work = 0.0
	elif str(craft.state) == "working":
		_fly_toward(craft, wreck.pos, dt, float(craft.speed) * 0.2)
		craft.work = float(craft.work) + dt
		if float(craft.work) >= float(craft.work_step) and not bool(craft.did_job):
			craft.did_job = true
			var result = str(sim.try_salvage(str(wreck.id)))
			if result == "full":
				sim.say("Hold is full. The tender leaves the wreck where it is.")
				craft.did_job = false
			craft.state = "returning"
	else:
		_return_home(sim, craft, dt)


static func _step_shuttle(sim, craft, dt: float) -> void:
	if str(craft.state) == "outbound":
		var dist = _fly_toward(craft, sim.pocket_pos, dt, float(craft.speed))
		if dist < 24.0:
			craft.state = "working"
			craft.work = 0.0
	elif str(craft.state) == "working":
		_fly_toward(craft, sim.pocket_pos, dt, 30.0)
		craft.work = float(craft.work) + dt
		if float(craft.work) >= float(craft.work_step) and not bool(craft.did_job):
			craft.did_job = true
			PocketRules.confirm_walk(sim)
			craft.state = "returning"
	else:
		_return_home(sim, craft, dt)


static func _step_pathfinder(sim, craft, dt: float) -> void:
	if sim.planet(str(craft.target)) != null:
		_step_probe(sim, craft, dt)
		return
	var node := PlasmaHarvest.by_id(sim, str(craft.target))
	if node.is_empty():
		craft.state = "returning"
		_return_home(sim, craft, dt)
		return
	if str(craft.state) == "outbound":
		var dist := _fly_toward(craft, node.pos, dt, float(craft.speed))
		if dist < 34.0:
			var seen := PlasmaHarvest.load_line(sim, node)
			if str(sim.beacon.get("source", "")) != "quest":
				sim.beacon = {
					"pos": node.pos,
					"name": str(node.name),
					"line": seen,
				}
				sim.say("Pathfinder marks %s. %s." % [node.name, seen])
				sim.sfx("scan_done")
			else:
				sim.say("Pathfinder sees %s. %s. The charter mark stays on the chart." % [node.name, seen])
			craft.state = "returning"
	else:
		_return_home(sim, craft, dt)


static func _step_prospector(sim, craft, dt: float) -> void:
	var node := PlasmaHarvest.by_id(sim, str(craft.target))
	if node.is_empty():
		craft.state = "returning"
		_return_home(sim, craft, dt)
		return
	if str(craft.state) == "outbound":
		var dist := _fly_toward(craft, node.pos, dt, float(craft.speed))
		if dist < 28.0:
			craft.state = "working"
			craft.work = 0.0
	elif str(craft.state) == "working":
		_fly_toward(craft, node.pos, dt, float(craft.speed) * 0.25)
		craft.work = float(craft.work) + dt
		if float(craft.work) >= float(craft.work_step) and not bool(craft.did_job):
			craft.did_job = true
			var rich := PlasmaHarvest.remaining(node) >= 4
			var result := PlasmaHarvest.siphon(sim, str(node.id))
			var second := ""
			if rich and result == "":
				second = PlasmaHarvest.siphon(sim, str(node.id))
			if result == "full":
				sim.say("Hold is full. The prospector is coming home empty.")
				craft.did_job = false
			elif second == "full":
				sim.say("The hold took one cut. The second stays in the seam.")
			craft.state = "returning"
	else:
		_return_home(sim, craft, dt)


static func _catch_speed(ship: Dictionary, craft: Dictionary) -> float:
	var cruise: float = ship.vel.length()
	return cruise+70. if craft.battery<=0. else maxf(craft.speed,cruise+90.)


static func return_eta(ship: Dictionary, craft: Dictionary) -> float:
	var gap: Vector2 = ship.pos-craft.pos
	if Wing.is_combat(craft.def_id):
		# Escort steering matches the keel velocity and eases into the rack.
		var pace: float = 70. if craft.battery<=0. else craft.speed*1.1
		var dist := maxf(48.,gap.length())
		return maxf(0.,dist-pace)/pace+log(minf(dist,pace)/48.)
	var closing: float = _catch_speed(ship,craft)-ship.vel.dot(gap.normalized())
	return maxf(0.,gap.length()-46.)/maxf(1.,closing)


static func _return_home(sim, craft, dt: float) -> void:
	if not sim.player.alive:
		_fly_toward(craft, sim.player.pos, dt, float(craft.speed))
		return
	var catch := _catch_speed(sim.player,craft)
	var dist = _fly_toward(craft, sim.player.pos, dt, catch)
	if dist < 46.0:
		var mission: Dictionary = craft.get("mission",{})
		var target := str(craft.target)
		_dock(sim, craft)
		if _continue_mission(sim,craft,mission,target):
			return
		sim.say("%s is back in the rack." % craft.name)
		sim.sfx("dock")


static func _dock(sim, craft) -> void:
	craft.erase("mission")
	craft.state = "docked"
	if Wing.is_combat(str(craft.def_id)):
		Wing.dock(sim, craft)
	craft.battery = float(craft.max_battery)
	craft.vel = Vector2.ZERO
	craft.pos = sim.player.pos
	craft.work = 0.0
	craft.layers_done = 0
	craft.did_job = false
	craft.target = ""


static func _depart(sim, craft, target: String) -> void:
	craft.erase("mission")
	craft.state = "outbound"
	craft.target = target
	craft.pos = sim.player.pos + Vector2.from_angle(sim.player.rot) * 36.0
	craft.vel = sim.player.vel
	craft.rot = sim.player.rot
	craft.work = 0.0
	craft.layers_done = 0
	craft.did_job = false


static func _fly_toward(craft, target: Vector2, dt: float, speed: float) -> float:
	var to = target - craft.pos
	var dist = to.length()
	if dist <= 1.0:
		craft.pos = target
		craft.vel = Vector2.ZERO
		return 0.0
	var dir = to / dist
	Wing._swing(craft, dir.angle(), 5.0, dt)
	var step = speed * dt
	if step >= dist:
		craft.pos = target
		craft.vel = dir * speed
		return 0.0
	craft.pos += dir * step
	craft.vel = dir * speed
	return dist - step


static func _orbit_point(planet, from: Vector2) -> Vector2:
	var dir = from - planet.pos
	if dir.length() < 1.0:
		dir = Vector2.RIGHT
	return planet.pos + dir.normalized() * (float(planet.radius) + 56.0)


static func _first_docked(sim, def_id: String, uid := ""):
	for craft in sim.craft:
		if uid != "" and str(craft.uid) != uid:
			continue
		if str(craft.def_id) == def_id and str(craft.state) == "docked":
			return craft
	return null


static func _any_of(sim, def_id: String):
	for craft in sim.craft:
		if str(craft.def_id) == def_id:
			return craft
	return null


static func _next_scan_target(sim):
	var best = null
	var best_dist = 1.0e12
	for planet in sim.planets:
		if _targeted(sim, str(planet.id)):
			continue
		if sim.dossier_complete(str(planet.id)):
			continue
		var dist = sim.player.pos.distance_to(planet.pos)
		if dist < best_dist:
			best_dist = dist
			best = planet
	if best != null:
		return best
	best_dist = 1.0e12
	for planet in sim.planets:
		if _targeted(sim, str(planet.id)):
			continue
		var dist = sim.player.pos.distance_to(planet.pos)
		if dist < best_dist:
			best_dist = dist
			best = planet
	return best


static func _next_harvest_target(sim):
	var best = null
	var best_dist = 1.0e12
	for planet in sim.planets:
		if not sim.dossier_complete(str(planet.id)):
			continue
		if int(sim.deposits.get(planet.id, 0)) <= 0:
			continue
		var dist = sim.player.pos.distance_to(planet.pos)
		if dist < best_dist:
			best_dist = dist
			best = planet
	return best


static func _claimed_wreck(sim, id: String) -> bool:
	for boat in sim.craft:
		if boat.def_id=="salvage_tender" and boat.state in ["outbound","working"] and boat.target==id:
			return true
	return false


static func _nearest_wreck(sim):
	var best = null
	var best_dist = 1.0e12
	for wreck in sim.wrecks:
		if bool(wreck.stripped) or _claimed_wreck(sim,wreck.id):
			continue
		var dist = sim.player.pos.distance_to(wreck.pos)
		if dist < best_dist:
			best_dist = dist
			best = wreck
	return best


static func _targeted(sim, planet_id: String) -> bool:
	for craft in sim.craft:
		var kind := str(craft.def_id)
		if kind != "survey_probe" and kind != "pathfinder":
			continue
		if str(craft.state) == "docked" or str(craft.state) == "lost":
			continue
		if str(craft.target) == planet_id:
			return true
	return false


static func _open_dossier(sim):
	var best = null
	var best_dist := 1.0e12
	for planet in sim.planets:
		if sim.dossier_complete(str(planet.id)):
			continue
		if _targeted(sim, str(planet.id)):
			continue
		var dist: float = sim.player.pos.distance_to(planet.pos)
		if dist < best_dist:
			best_dist = dist
			best = planet
	return best


static func _richest_meteor(sim) -> Dictionary:
	var best: Dictionary = {}
	var best_n := 0
	for node in sim.nodes:
		if str(node.kind) != "meteor":
			continue
		var n := PlasmaHarvest.remaining(node)
		if n > best_n:
			best_n = n
			best = node
	return best


static func _nearest_meteor(sim, craft) -> Dictionary:
	var best: Dictionary = {}
	var best_d := one_way_range(craft)
	for node in sim.nodes:
		if str(node.kind) != "meteor":
			continue
		if PlasmaHarvest.remaining(node) <= 0:
			continue
		if _boat_targeted(sim, str(node.id)):
			continue
		var dist: float = sim.player.pos.distance_to(node.pos)
		if dist <= best_d:
			best_d = dist
			best = node
	return best


static func _boat_targeted(sim, node_id: String) -> bool:
	for craft in sim.craft:
		if str(craft.state) == "docked" or str(craft.state) == "lost":
			continue
		if str(craft.target) == node_id:
			return true
	return false


static func _errand(def_id: String) -> String:
	match def_id:
		"survey_probe":
			return "the survey"
		"harvest_drone":
			return "the seam"
		"salvage_tender":
			return "the wreck"
		"away_shuttle":
			return "the walk"
		"fighter", "picket", "maul":
			return "the fight"
		"mender":
			return "the mend"
		"pathfinder":
			return "the mark"
		"prospector":
			return "the cut"
	return "the job"


static func _pretty(def_id: String) -> String:
	return def_id.replace("_", " ")
