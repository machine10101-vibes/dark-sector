extends RefCounted
## Spawn from tile seeds, never timers. Passive grazers stay out of combat targeting.
const SPECIES := {
	"cinder":{"hunter":"Scoria ram","grazer":"Ash newt","attack":"Charge","hp":142,
		"speed":2.3,"reach":5.8,"wind":1.05,"damage":35.,"area":1.22,"cooldown":2.4},
	"mire":{"hunter":"Bog mantis","grazer":"Lantern moth","attack":"Spore burst","hp":84,
		"speed":2.05,"reach":7.6,"wind":1.32,"damage":22.,"area":2.25,"cooldown":2.15},
	"vellum":{"hunter":"Shard wolf","grazer":"Rime hare","attack":"Pounce","hp":108,
		"speed":3.45,"reach":4.6,"wind":.83,"damage":28.,"area":1.65,"cooldown":1.65},
}


static func populate(run, region: Dictionary) -> void:
	var tile: Vector2i = region.tile
	if tile == Vector2i.ZERO and run.pad:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = region.seed+813
	var food: Vector2 = region.pos
	var habitat: Dictionary = run.atlas.biome(food-run.base)
	var lush: bool = habitat.id in ["ember_kale","lamp_lichen","glasswheat","rime_reed"]
	var prime := tile == Vector2i.ZERO
	var den := food+Vector2(4.1,3.7) if prime else food+Vector2.from_angle(rng.randf()*TAU)*5.
	var spec: Dictionary = SPECIES[run.site]
	if not run.cleared.has([tile,2]) and (prime or (not region.guarded and rng.randf()<(.58 if lush else .39))):
		run.serial += 1
		run.units.append({"id":run.serial,"slot":2,"tile":tile,"pos":den,"home":den,"hp":spec.hp,
			"max":spec.hp,"heavy":run.site=="cinder","speed":spec.speed,"wind":0.,"wait":.45,
			"flash":0.,"stride":0.,"face":den.direction_to(run.pos),"species":spec,
			"target":den,"travel":0.,"alert":0.,"leap":0.,"connected":false})
	# Small groups feed near seams and return after a disturbance.
	var count := 3 if lush else (1 if region.guarded else 2)
	for j in count:
		var home := food+Vector2(-2.5-j*.91,2.3+j*.38) if prime else food+Vector2.from_angle(rng.randf()*TAU)*3.
		run.serial += 1
		run.herd.append({"id":run.serial,"tile":tile,"pos":home,"home":home,"stride":rng.randf()*TAU,
			"face":Vector2.from_angle(rng.randf()*TAU),"alarm":false})


static func graze(run, animal: Dictionary, dt: float) -> void:
	var threat: Vector2 = run.pos
	var distance := threat.distance_squared_to(animal.pos)
	for unit in run.units:
		if unit.has("species") and animal.pos.distance_squared_to(unit.pos)<distance:
			distance = animal.pos.distance_squared_to(unit.pos)
			threat = unit.pos
	animal.alarm = distance < (49. if animal.alarm else 20.)
	var phase: float = run.elapsed*.48+animal.id*2.41
	var goal: Vector2 = animal.home+Vector2.from_angle(phase)*1.57
	if animal.alarm:
		goal = animal.pos+threat.direction_to(animal.pos).rotated(.31)*4.
	var speed := 4.8 if animal.alarm else .82
	var next: Vector2 = run._move(animal.pos,animal.pos.direction_to(goal)*minf(dt*speed,animal.pos.distance_to(goal)))
	# Keep a grazer associated with its home tile even during a long pursuit.
	next = animal.home+(next-animal.home).limit_length(12.)
	if next.distance_squared_to(animal.pos) > .000001:
		animal.face = animal.pos.direction_to(next)
	animal.stride += next.distance_to(animal.pos)*4.
	animal.pos = next


static func hunt(run, u: Dictionary, dt: float) -> void:
	var spec: Dictionary = u.species
	var dist: float = u.pos.distance_to(run.pos)
	u.flash = maxf(0,u.flash-dt)
	u.wait -= dt
	u.alert = maxf(0,u.alert-dt)
	if dist < 6.3 or u.flash > 0.:
		u.alert = 5.
	if u.travel > 0.:
		_strike(run,u,dt)
		return
	if u.wind > 0.:
		u.wind = maxf(0,u.wind-dt)
		if u.wind == 0.:
			u.travel = .42 if run.site=="vellum" else .49
			u.connected = false
		return
	var goal: Vector2 = u.home+Vector2.from_angle(run.elapsed*.39+u.id)*1.56
	var speed := .9
	if u.alert > 0. and u.home.distance_to(run.pos)<17.:
		# Step back after contact, keeping the original heading on a direct hit.
		if dist > .001:
			u.face = u.pos.direction_to(run.pos)
		if dist < 1.7 and u.wait > 0.:
			var retreat: Vector2 = run._move(u.pos,-u.face*minf(1.7-dist,dt*3.35))
			u.stride += u.pos.distance_to(retreat)*3.6
			u.pos = retreat
			return
		if dist <= spec.reach and u.wait <= 0. and run._distance(u.pos,u.face,dist) >= dist-.01:
			u.target = run.pos
			u.wind = spec.wind
			return
		if dist < spec.reach*.63:
			u.stride = 0.
			return
		goal = u.pos+run._pursue(u.pos)
		speed = u.speed
	else:
		# Stalk the nearest forager while keeping a territory around the den.
		var best := 64.
		for animal in run.herd:
			var d: float = u.pos.distance_squared_to(animal.pos)
			if d < best and u.home.distance_squared_to(animal.pos)<81.:
				goal = animal.pos
				best = d
				speed = 1.64
	u.face = u.pos.direction_to(goal)
	var next: Vector2 = run._move(u.pos,u.face*minf(speed*dt,u.pos.distance_to(goal)))
	u.stride += u.pos.distance_to(next)*3.6
	u.pos = next


static func _strike(run, u: Dictionary, dt: float) -> void:
	var before: Vector2 = u.pos
	var step := minf(dt,u.travel)
	if run.site != "mire":
		u.pos = run._move(u.pos,(u.target-u.pos)*(step/u.travel))
	u.travel = maxf(0,u.travel-step)
	var impact: Vector2 = u.target if run.site=="mire" else u.pos
	if run.site=="vellum":
		u.leap = sin(PI*u.travel/.42)*1.28
	if run.site=="cinder":
		impact = Geometry2D.get_closest_point_to_segment(run.pos,before,u.pos) if before != u.pos else u.pos
	if (run.site=="cinder" or u.travel == 0.) and not u.connected:
		var dist: float = impact.distance_to(run.pos)
		if dist <= u.species.area and run._distance(impact,impact.direction_to(run.pos),dist)>=dist-.01:
			u.connected = true
			if run.dash <= 0.:
				run.hurt_player(u.species.damage)
	if u.travel == 0.:
		u.wait = u.species.cooldown
		run.events.append(["strike",impact])
