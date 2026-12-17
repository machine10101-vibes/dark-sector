class_name QuestLog
extends RefCounted

## Authored steps live in data/quests.json. Completing the last step mutates the Reach.


static func entries(defs: Dictionary, sim) -> Array:
	var out: Array = []
	var class_id := str(sim.player.class_id)
	for quest_id in defs.quests.keys():
		var quest: Dictionary = defs.quests[quest_id]
		if str(quest.get("ship", "")) != "" and str(quest.ship) != class_id:
			continue
		var state := str(sim.quest_flags.get(quest_id, quest.get("state", "dormant")))
		var steps: Array = quest.get("steps", [])
		var step := int(sim.quest_flags.get(str(quest_id) + "_step", 0))
		var objective := ""
		if state != "done" and step < steps.size():
			objective = str(steps[step].get("text", ""))
		var summary := str(quest.summary)
		if state == "done":
			summary = str(quest.get("reward", {}).get("line", summary))
		out.append({
			"id": quest_id,
			"title": quest.title,
			"kind": quest.kind,
			"state": state,
			"summary": summary,
			"objective": objective,
		})
	if bool(sim.quest_flags.get("hollow_latch_surveyed", false)):
		out.append({
			"id": "hollow_latch_surveyed",
			"title": "Latch walked",
			"kind": "systemic",
			"state": "done",
			"summary": "Boots on Hollow Latch. The pocket is confirmed for a Claim Core.",
			"objective": "",
		})
	return out


static func advance(sim) -> void:
	if sim.player == null or not bool(sim.player.get("alive", false)):
		return
	_note_travel(sim)
	var class_id := str(sim.player.class_id)
	for quest_id in sim.defs.quests.keys():
		var quest: Dictionary = sim.defs.quests[quest_id]
		if str(quest.get("ship", "")) != "" and str(quest.ship) != class_id:
			continue
		if str(sim.quest_flags.get(quest_id, quest.get("state", "dormant"))) == "done":
			continue
		var steps: Array = quest.get("steps", [])
		var key := str(quest_id) + "_step"
		var step := int(sim.quest_flags.get(key, 0))
		if step >= steps.size() or not _met(sim, steps[step].get("need", {})):
			continue
		step += 1
		sim.quest_flags[key] = step
		sim.say(str(steps[step - 1].get("done", quest.title)))
		if step < steps.size():
			sim.quest_flags[quest_id] = "open"
			continue
		sim.quest_flags[quest_id] = "done"
		var reward: Dictionary = quest.get("reward", {})
		for flag in quest.get("reward_if", {}).keys():
			if bool(sim.quest_flags.get(str(flag), false)):
				reward = quest.reward_if[flag]
				break
		_reward(sim, reward)


static func _note_travel(sim) -> void:
	if bool(sim.quest_flags.get("crossed_the_slat", false)):
		return
	var belt: Dictionary = sim.defs.system.get("belt", {})
	var radial := absf(sim.player.pos.length() - float(belt.get("radius", 3680)))
	if radial <= float(belt.get("width", 420)) * 0.5:
		sim.quest_flags["crossed_the_slat"] = true
		sim.say("The Slat is behind the keel. You are still flying.")


static func _met(sim, need: Dictionary) -> bool:
	if need.has("module") and not sim.player.modules.has(str(need.module)):
		return false
	for planet_id in need.get("dossiers", []):
		if not sim.dossier_complete(str(planet_id)):
			return false
	if need.has("flag") and not bool(sim.quest_flags.get(str(need.flag), false)):
		return false
	var any: Array = need.get("any", [])
	if not any.is_empty():
		var hit := false
		for flag in any:
			if bool(sim.quest_flags.get(str(flag), false)):
				hit = true
				break
		if not hit:
			return false
	if need.has("claim") and not bool(sim.claim.get(str(need.claim), false)):
		return false
	return true


static func headline(defs: Dictionary, sim) -> String:
	var dormant := ""
	for entry in entries(defs, sim):
		var objective := str(entry.get("objective", ""))
		if objective == "":
			continue
		var line := "%s — %s" % [entry.title, objective]
		if str(entry.state) == "open":
			return line
		if str(entry.state) == "dormant" and str(entry.id).begins_with("origin_") and dormant == "":
			dormant = line
	return dormant


static func _reward(sim, reward: Dictionary) -> void:
	var line := str(reward.get("say", ""))
	if line != "":
		sim.say(line)
		sim.banner = line
		sim.banner_t = 0.0
	if reward.has("beacon"):
		var spec: Dictionary = reward.beacon
		var at: Vector2 = sim.pocket_pos
		if str(spec.get("at", "pocket")) != "pocket":
			var body = sim.planet(str(spec.at))
			if body != null:
				at = body.pos
		var offset: Array = spec.get("offset", [0, 0])
		sim.beacon = {
			"pos": at + Vector2(float(offset[0]), float(offset[1])),
			"name": str(spec.name),
			"line": str(spec.get("line", "")),
			"source": "quest",
		}
	if reward.has("patrol"):
		_patrol(sim, reward.patrol)


static func _patrol(sim, spec: Dictionary) -> void:
	var posted := 0
	var limit := int(spec.get("count", 0))
	for actor in sim.actors:
		if str(actor.team) != str(spec.get("team", "")) or not bool(actor.alive):
			continue
		if spec.has("radius_mul"):
			actor.ai.radius = float(actor.ai.radius) * float(spec.radius_mul)
		if spec.has("post") and posted < limit:
			actor.home = sim.pocket_pos if str(spec.post) == "pocket" else sim.planet(str(spec.post)).pos
			actor.ai.radius = float(spec.get("radius", actor.ai.radius))
			posted += 1
