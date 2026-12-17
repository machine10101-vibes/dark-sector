extends RefCounted

## Stamp a visual signature at launch. A craft can share its captain's agent ID,
## and a shot can outlive the hull or the fitting that launched it.
static func for_ship(unit: Dictionary) -> String:
	var fitted: Array = unit.get("modules", [])
	if "shard_lance" in fitted:
		return "energy"
	if "coil_cannon" in fitted:
		return "burst"
	if "gun_sponson" in fitted:
		return "missile"
	match str(unit.get("class_id", unit.get("def_id", ""))):
		"vesper", "cutter": return "energy"
		"anvil": return "bomb"
		"skiff":
			match str(unit.agent_id).get_slice(":", 2):
				"1": return "missile"
				"2": return "bomb"
	return "burst"


static func for_boss(rank: int, special: bool, speed: float) -> String:
	if not special:
		return ["burst", "missile", "energy", "bomb"][(rank - 1) % 4]
	match rank:
		1, 4: return "missile"
		2: return "burst"
		5: return "bomb"
		7: return "bomb" if speed < 150 else "missile"
		8: return "burst" if speed > 500 else "missile"
		9: return "energy" if speed > 400 else "bomb"
		10: return "missile" if speed > 700 else "energy"
		_: return "energy"
