extends SceneTree

var fails := 0


func _init() -> void:
	var up := TouchPad.stick_cmd(Vector2(0, -80), 70.0)
	_check(float(up.thrust) == 1.0 and float(up.rot) == 0.0, "stick up thrusts")
	var back := TouchPad.stick_cmd(Vector2(0, 80), 70.0)
	_check(float(back.retro) == 1.0, "stick down retros")
	var left := TouchPad.stick_cmd(Vector2(-80, 0), 70.0)
	_check(float(left.rot) == -1.0, "stick left yaws")
	var right := TouchPad.stick_cmd(Vector2(80, 0), 70.0)
	_check(float(right.rot) == 1.0, "stick right yaws")
	var idle := TouchPad.stick_cmd(Vector2(4, -4), 70.0)
	_check(float(idle.thrust) == 0.0 and float(idle.rot) == 0.0, "a small nudge stays idle")
	_check(int(load_ships()) == 5, "Needle gun stays 5")
	if fails == 0:
		print("TOUCH HELM PASS")
	else:
		print("TOUCH HELM FAIL %d" % fails)
	quit(fails)


func load_ships() -> int:
	var ships: Dictionary = Serde.load_json("res://data/ships.json")
	return int(ships.vesper.gun.damage)


func _check(cond: bool, message: String) -> void:
	if cond:
		print("ok: %s" % message)
	else:
		fails += 1
		print("FAIL: %s" % message)
