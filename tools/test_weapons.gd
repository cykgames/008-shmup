extends Node
## Headless tests for WeaponDefs / BulletPattern / WeaponSystem.
## Run: godot --headless --path . res://tools/test_weapons.tscn

class StubPlayer:
	extends Node2D
	var energy := 100
	func add_energy(amount: int) -> void:
		energy = clampi(energy + amount, 0, 100)

class FakeEnemy:
	extends Node2D
	var destroyed := false
	func destroy() -> void:
		destroyed = true

const EXPECTED_DPS := {
	"vulcan": [70.0, 100.0, 136.4, 166.7, 200.0],
	"spread": [75.0, 100.0, 135.5, 168.8, 200.0],
	"laser": [66.7, 100.0, 133.3, 166.7, 200.0],
	"homing": [63.6, 100.0, 136.4, 167.4, 200.0],
	"plasma": [64.7, 100.0, 134.3, 167.6, 200.0],
	"wave": [66.7, 100.0, 136.4, 166.7, 200.0],
}

var _failures: Array = []

func _check(cond: bool, label: String) -> void:
	if not cond:
		_failures.append(label)
		print("FAIL: ", label)

func _ready() -> void:
	_test_defs()
	_test_dps()
	_test_fan()
	_test_homing_step()
	_test_system()
	if _failures.is_empty():
		print("RESULT=PASS")
		get_tree().quit(0)
	else:
		print("RESULT=FAIL failures=", _failures.size())
		get_tree().quit(1)

func _test_defs() -> void:
	_check(WeaponDefs.weapon_ids().size() == 6, "6 weapons")
	for id in WeaponDefs.weapon_ids():
		var d := WeaponDefs.def(id)
		_check(not d.is_empty(), "def " + id)
		_check(d.get("power_table", []).size() == 5, id + " has 5 powers")
		for p in range(1, 6):
			var s := WeaponDefs.power_spec(id, p)
			_check(not s.is_empty(), id + " P" + str(p) + " exists")
			_check(int(s.get("shots", 0)) >= 1, id + " P" + str(p) + " shots>=1")
			_check(int(s.get("damage", 0)) > 0, id + " P" + str(p) + " damage>0")
			_check(float(s.get("interval", 0.0)) > 0.0, id + " P" + str(p) + " interval>0")
			_check(float(s.get("speed", 0.0)) > 0.0, id + " P" + str(p) + " speed>0")
			_check(int(s.get("energy_cost", 0)) > 0, id + " P" + str(p) + " energy>0")
	_check(WeaponDefs.power_spec("nope", 1).is_empty(), "unknown id -> {}")
	_check(WeaponDefs.power_spec("vulcan", 6).is_empty(), "power 6 -> {}")

func _test_dps() -> void:
	var table := WeaponDefs.dps_table()
	for id in EXPECTED_DPS.keys():
		for p in range(5):
			var got: float = table[id][p]
			var want: float = EXPECTED_DPS[id][p]
			_check(absf(got - want) <= want * 0.10,
				"DPS %s P%d got %.2f want %.1f" % [id, p + 1, got, want])

func _test_fan() -> void:
	_check(BulletPattern.fan_offsets(1, 16.0) == [0.0], "fan count 1")
	var f := BulletPattern.fan_offsets(5, 28.0)
	_check(f.size() == 5, "fan count 5")
	_check(is_equal_approx(f[0], -14.0) and is_equal_approx(f[4], 14.0), "fan endpoints +-14")
	_check(is_equal_approx(f[0], -f[4]) and is_equal_approx(f[1], -f[3]), "fan symmetric")
	_check(is_equal_approx(f[2], 0.0), "fan centre 0")

func _test_homing_step() -> void:
	var r := BulletPattern.homing_step(Vector2.RIGHT, Vector2.UP, 90.0, 0.1)
	_check(is_equal_approx(r.angle(), deg_to_rad(-9.0)), "homing turns 9 deg in 0.1s @90dps")
	var r2 := BulletPattern.homing_step(Vector2.RIGHT, Vector2.LEFT, 90.0, 0.1)
	_check(is_equal_approx(absf(r2.angle()), deg_to_rad(9.0)), "homing never exceeds turn rate")
	var r3 := BulletPattern.homing_step(Vector2.RIGHT, Vector2.UP, 360.0, 1.0)
	_check(r3.distance_to(Vector2.UP) < 0.001, "homing reaches target when budget allows")

func _test_system() -> void:
	var player := StubPlayer.new()
	player.position = Vector2(0, 0)
	add_child(player)
	var ws := WeaponSystem.new()
	player.add_child(ws)
	ws.weapon_id = "vulcan"
	ws.power = 1
	ws.bombs = 0
	_check(not ws.use_bomb(), "use_bomb false at 0 bombs")
	ws.bombs = 1
	_check(not ws.use_bomb(), "use_bomb false with no targets")
	var before := player.get_child_count()
	_check(ws.try_fire(), "try_fire spawns bullet")
	_check(player.get_child_count() > before, "bullet added to tree")
	_check(player.energy == 98, "energy cost 2 deducted, got " + str(player.energy))
	_check(not ws.try_fire(), "cooldown blocks immediate refire")
	ws._cooldown = 0.0
	player.energy = 1
	_check(not ws.try_fire(), "insufficient energy -> false")
	player.energy = 100
	ws._cooldown = 0.0
	ws.upgrade_power()
	_check(ws.power == 2, "upgrade_power")
	ws.downgrade_power()
	_check(ws.power == 1, "downgrade_power")
	ws.set_weapon("laser")
	_check(ws.weapon_id == "laser", "set_weapon laser")
	ws.set_weapon("bogus")
	_check(ws.weapon_id == "laser", "set_weapon rejects unknown")
	var enemy := FakeEnemy.new()
	enemy.position = Vector2(100, -100)
	add_child(enemy)
	enemy.add_to_group("enemies")
	ws.bombs = 1
	_check(ws.use_bomb(), "use_bomb true with target")
	_check(ws.bombs == 0, "bomb decremented")
	_check(enemy.destroyed, "bomb destroys enemy via public path")
