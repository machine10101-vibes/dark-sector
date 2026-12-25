extends RefCounted

# Metres on a normalized keel plan. Local +X is the bow. A shot aimed
# through the stern at the core has to pass the drive first.
const CENTERS := {"Sensors": .30, "Core": 0., "Drive": -.30}
const LIMIT := {"Sensors": 12., "Core": 20., "Drive": 15.}
const FACE := ["FRONT", "STARBOARD", "AFT", "PORT"]
const PLATE := {"vesper": 21., "anvil": 42., "kestrel": 34., "cutter": 29., "skiff": 24.}
const KITS := ["Stock", "Bulwark", "Runner"]
const LIVERY := {"Frost": Color("6aedff"), "Ember": Color("ff8954"), "Iris": Color("b297ff")}
const ROUNDS := ["pivot", "broadside", "starfall", "arc", "seeker", "flak"]
const STRIKE := [9., 17., 11., 32., 9., 5.]
const PIERCE := [27., 37., 32., 61., 40., 11.]
const EFFECT := {"Sensors": "Missile lock lost", "Core": "Battery cycles slower", "Drive": "Maneuver thrust halved"}


static func entry_face(bearing: float, aim: String) -> int:
	var dir := Vector2.from_angle(bearing)
	var x := .5 - signf(dir.x) * float(CENTERS.get(aim,0.))
	if x * absf(dir.y) < .22 * absf(dir.x):
		return 0 if dir.x > 0 else 2
	return 1 if dir.y > 0 else 3


static func arc_damage(charge: float) -> float:
	return lerpf(8.,32.,clampf(charge,0.,1.))


static func solve(hull: String, bearing: float, style: String, power: float, kit := "Stock", aim := "Core") -> Dictionary:
	var dir := Vector2.from_angle(bearing)
	var center := Vector2(CENTERS.get(aim, 0.), 0)
	# Entry point on a rectangular citadel with separately graded faces.
	var x := (.5 - signf(dir.x) * center.x) / maxf(absf(dir.x), .0001)
	var z := .22 / maxf(absf(dir.y), .0001)
	var face := entry_face(bearing, aim)
	var normal := absf(dir.x) if face % 2 == 0 else absf(dir.y)
	var thickness := float(PLATE.get(hull, 26.)) * float([1., .76, .55, .76][face])
	thickness *= 1.22 if kit == "Bulwark" else (.78 if kit == "Runner" else 1.)
	var armor := thickness / normal
	var index := maxi(0, ROUNDS.find(style))
	var depth := float(PIERCE[index]) * sqrt(clampf(power / STRIKE[index], 0., 2.))
	var entry := center + dir * minf(x,z)
	var first := aim
	var nearest := INF
	for key in CENTERS:
		var t := Geometry2D.segment_intersects_circle(entry, center, Vector2(CENTERS[key], 0.), .107)
		if t >= 0 and t < nearest:
			first = key
			nearest = t
	var through := depth >= armor
	var burst := through and style in ["broadside", "starfall", "seeker"]
	var residual := clampf(1. - armor / maxf(.001, depth), 0., 1.)
	var damage := power * (.48 + residual + (.48 if burst else 0.)) if through else 0.
	return {
		"face": FACE[face], "angle": rad_to_deg(acos(clampf(normal, 0., 1.))),
		"armor": armor, "depth": depth, "entry": entry, "system": first,
		"result": ("INTERNAL BURST" if burst else "PENETRATION") if through else "STOPPED",
		"module": minf(LIMIT[first],damage), "hull": power if through else power * .30,
		"stop": entry.lerp(center, nearest) if through and nearest <= 1. else entry,
	}


static func disabled(unit: Dictionary, system: String) -> bool:
	return float(unit.get("trauma", {}).get(system, 0.)) >= LIMIT[system]


static func hit(unit: Dictionary, bearing: float, style: String, amount: float, pin := "") -> Dictionary:
	var shot := solve(unit.class_id, bearing, style, amount, unit.get("plating", "Stock"), pin if pin != "" else unit.get("pin", "Core"))
	var key: String = shot.system
	shot.report = shot.result
	var remaining := float(LIMIT[key]) - float(unit.get("trauma",{}).get(key,0.))
	shot.module = clampf(shot.module,0.,maxf(0.,remaining))
	if shot.module > 0.:
		if not unit.has("trauma"):
			unit.trauma = {}
		unit.trauma[key] = minf(LIMIT[key], float(unit.trauma.get(key, 0.)) + shot.module)
		shot.report = key.to_upper() + (" OFFLINE" if disabled(unit, key) else " HIT")
	return shot


static func speed(kit: String) -> float:
	return .8 if kit == "Bulwark" else (1.2 if kit == "Runner" else 1.)
