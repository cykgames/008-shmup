extends Node
class_name LevelRunner
## Campaign level driver (008-shmup raiden rebuild). Parent adds this node
## to the main scene and calls start_level() for campaign mode; it replaces
## WaveDirector for campaign play (WaveDirector stays for endless mode).
##
## Reads LevelDefs.level_config(), spawns each wave's formations via
## PoolUtil, waits until the "enemies" group is empty, then advances.
## Boss levels spawn the chapter boss after the intro waves. Headless-safe:
## no rendering-server calls in _init; all node lookups use
## get_node_or_null and no-op when the sibling is absent.

signal level_wave_started(wave_index: int)
signal level_cleared(level: int, score_bonus: int, stars: int)
signal boss_started(boss_id: String)
signal boss_defeated(boss_id: String)

const LevelDefsScript = preload("res://Scripts/levels/LevelDefs.gd")
const REGISTRY_PATH := "res://Scripts/enemies/EnemyRegistry.gd"
const SIMPLE_SCENE_PATH := "res://Scenes/enemies/simple_enemy.tscn"
const POWER_SCENE_PATH := "res://Scenes/pickups/power_pickup.tscn"
const WAVE_TIMEOUT := 90.0

## Power-up drop weights (weapons_pickups.md section 2): P30 W12 B14 S8 H20 L1 E15.
const DROP_WEIGHTS := {
	"P": 30, "W": 12, "B": 14, "S": 8, "H": 20, "L": 1, "E": 15,
}

@export var simple_enemy: PackedScene

var current_level := 0
var current_wave_index := -1
## Parent may set these before/while a level runs; used for the clear bonus.
var deaths := 0
var bombs_used := 0

var _config: Dictionary = {}
var _state := "idle"  # idle | gap | clear | boss_gap | boss | done
var _gap_t := 0.0
var _wave_t := 0.0
var _boss_node: Node = null
var _boss_id := ""
var _boss_done := false
var _fallback_scene: PackedScene = null

func start_level(level: int) -> void:
	_config = LevelDefsScript.level_config(level)
	current_level = int(_config.get("level", level))
	current_wave_index = -1
	deaths = 0
	bombs_used = 0
	_boss_node = null
	_boss_id = String(_config.get("boss", ""))
	_boss_done = false
	_wave_t = 0.0
	_apply_theme()
	_apply_hazard()
	_state = "gap"
	_gap_t = 0.5

func abort() -> void:
	_state = "idle"
	_config = {}
	current_wave_index = -1
	_boss_node = null

func _apply_theme() -> void:
	var bg := get_node_or_null("../background")
	if bg != null and bg.has_method("apply_theme"):
		bg.call("apply_theme", clampi(int(_config.get("theme", 0)), 0, 9))

func _apply_hazard() -> void:
	var mm := get_node_or_null("../meteor_manager")
	if mm == null:
		return
	if String(_config.get("hazard", "")) != "":
		mm.set("max_meteors", clampi(int(_config.get("meteor_cap", 0)), 0, 50))
	else:
		mm.set("max_meteors", 0)

func _process(delta: float) -> void:
	if _state == "idle" or _state == "done":
		return
	_wave_t += delta
	match _state:
		"gap":
			_gap_t -= delta
			if _gap_t <= 0.0:
				_spawn_wave(current_wave_index + 1)
		"clear":
			if _wave_t >= WAVE_TIMEOUT:
				_advance_after_wave()
			elif get_tree().get_nodes_in_group("enemies").is_empty():
				_advance_after_wave()
		"boss_gap":
			_gap_t -= delta
			if _gap_t <= 0.0:
				_spawn_boss()
		"boss":
			if _boss_done:
				_finish_level()
			elif _wave_t >= WAVE_TIMEOUT:
				_boss_done = true
			elif _boss_node != null and not is_instance_valid(_boss_node):
				_boss_done = true

func _advance_after_wave() -> void:
	var waves: Array = _config.get("waves", [])
	if current_wave_index + 1 >= waves.size():
		if _boss_id != "":
			_state = "boss_gap"
			_gap_t = 1.0
			_wave_t = 0.0
		else:
			_finish_level()
		return
	_state = "gap"
	_gap_t = float(waves[current_wave_index].get("gap", 2.0))
	_wave_t = 0.0

func _spawn_wave(wave_index: int) -> void:
	var waves: Array = _config.get("waves", [])
	if wave_index < 0 or wave_index >= waves.size():
		_advance_after_wave()
		return
	current_wave_index = wave_index
	var wave: Dictionary = waves[wave_index]
	emit_signal("level_wave_started", wave_index)
	var formations: Array = wave.get("formations", [])
	for f in range(formations.size()):
		_spawn_formation(formations[f], wave_index, f)
	_state = "clear"
	_wave_t = 0.0

func _spawn_formation(formation: Dictionary, wave_index: int, formation_index: int) -> void:
	var enemy_id := String(formation.get("enemy", "simple"))
	var count := clampi(int(formation.get("count", 1)), 1, 12)
	var pattern := String(formation.get("pattern", "line"))
	var entry := String(formation.get("entry", "top"))
	var rng := RandomNumberGenerator.new()
	rng.seed = current_level * 7919 + wave_index * 31 + formation_index
	var size := _screen_size()
	for pos in _formation_positions(pattern, entry, count, size, rng):
		_spawn_enemy(enemy_id, pos, float(formation.get("hp_mul", 1.0)))

func _screen_size() -> Vector2:
	if is_inside_tree():
		var rect: Rect2 = get_viewport().get_visible_rect()
		if rect.size.x > 0.0 and rect.size.y > 0.0:
			return rect.size
	return Vector2(720.0, 1280.0)

func _formation_positions(pattern: String, entry: String, count: int, size: Vector2, rng: RandomNumberGenerator) -> Array:
	var positions: Array = []
	var cx := size.x * 0.5
	match pattern:
		"line":
			var total := float(count - 1) * 90.0
			for i in range(count):
				positions.append(Vector2(cx - total * 0.5 + float(i) * 90.0, -60.0))
		"vee":
			var leader := Vector2(cx, -60.0)
			positions.append(leader)
			var per_arm := (count - 1) / 2
			for i in range(1, per_arm + 1):
				var d := Vector2(sin(deg_to_rad(25.0)), cos(deg_to_rad(25.0))) * 70.0 * float(i)
				positions.append(leader + Vector2(-d.x, d.y))
				if positions.size() < count:
					positions.append(leader + Vector2(d.x, d.y))
		"column":
			match entry:
				"left":
					for i in range(count):
						positions.append(Vector2(-60.0, 200.0 + float(i) * 110.0))
				"right":
					for i in range(count):
						positions.append(Vector2(size.x + 60.0, 200.0 + float(i) * 110.0))
				_:
					for i in range(count):
						positions.append(Vector2(cx, -60.0 - float(i) * 110.0))
		"pincer":
			var left_n := (count + 1) / 2
			for i in range(left_n):
				positions.append(Vector2(-60.0, 200.0 + float(i) * 80.0))
			for i in range(count - left_n):
				positions.append(Vector2(size.x + 60.0, 200.0 + float(i) * 80.0))
		"swarm":
			var attempts := 0
			while positions.size() < count and attempts < count * 20:
				attempts += 1
				var p := Vector2(cx - 150.0 + rng.randf() * 300.0, -60.0 + rng.randf() * 200.0)
				var ok := true
				for other in positions:
					if p.distance_to(other) < 55.0:
						ok = false
						break
				if ok:
					positions.append(p)
			while positions.size() < count:
				positions.append(Vector2(cx + float(positions.size()) * 60.0 - 150.0, -60.0))
		"orbit":
			var center := Vector2(size.x * (0.33 + rng.randf() * 0.34), -80.0)
			var radius := clampf(float(count) * 14.0, 60.0, 160.0)
			for i in range(count):
				var a := TAU * float(i) / float(maxi(count, 1))
				positions.append(center + Vector2(cos(a), sin(a)) * radius)
		_:
			for i in range(count):
				positions.append(Vector2(cx + float(i - count / 2) * 90.0, -60.0))
	return positions

func _resolve_scene(enemy_id: String) -> PackedScene:
	if ResourceLoader.exists(REGISTRY_PATH):
		var registry = load(REGISTRY_PATH)
		if registry != null and registry.has_method("has") and registry.has_method("scene_for"):
			if registry.call("has", enemy_id):
				var scene = registry.call("scene_for", enemy_id)
				if scene is PackedScene:
					return scene
	return _simple_scene()

func _simple_scene() -> PackedScene:
	if simple_enemy != null:
		return simple_enemy
	if _fallback_scene == null and ResourceLoader.exists(SIMPLE_SCENE_PATH):
		_fallback_scene = load(SIMPLE_SCENE_PATH)
	return _fallback_scene

func _spawn_enemy(enemy_id: String, pos: Vector2, hp_mul: float) -> void:
	var scene := _resolve_scene(enemy_id)
	if scene == null or not is_inside_tree():
		return
	var node := PoolUtil.spawn(self, "enemy_" + enemy_id, scene)
	if node == null:
		return
	if node.has_method("set_meta"):
		node.set_meta("hp_mul", hp_mul)
	if node.has_signal("drop_roll") and not node.is_connected("drop_roll", _on_enemy_drop):
		node.connect("drop_roll", _on_enemy_drop)
	if node.has_method("setup"):
		node.call("setup", pos)

## Enemy death drop: weighted power-up kind, spawned through the pickup_power
## pool so steady-state allocation stays zero (W6 contract).
func _on_enemy_drop(pos: Vector2, elite: bool) -> void:
	_spawn_power_pickup(pos)
	if elite and randf() < 0.15:
		_spawn_power_pickup(pos + Vector2(30.0, 0.0))

func _spawn_power_pickup(pos: Vector2) -> void:
	if not is_inside_tree():
		return
	if not ResourceLoader.exists(POWER_SCENE_PATH):
		return
	# Deferred: enemy destroy() runs inside a physics callback; spawning the
	# pickup's Area2D there trips the query-flush guard.
	_spawn_power_pickup_now.call_deferred(pos)

func _spawn_power_pickup_now(pos: Vector2) -> void:
	if not is_inside_tree():
		return
	var scene: PackedScene = load(POWER_SCENE_PATH)
	var node := PoolUtil.spawn(self, "pickup_power", scene, get_parent())
	if node == null:
		return
	var kind := _roll_drop_kind()
	if node.has_method("setup"):
		node.call("setup", pos, kind)

func _roll_drop_kind() -> String:
	var total := 0
	for w in DROP_WEIGHTS.values():
		total += int(w)
	var roll := randi() % maxi(total, 1)
	for kind in DROP_WEIGHTS.keys():
		roll -= int(DROP_WEIGHTS[kind])
		if roll < 0:
			return String(kind)
	return "P"

func _spawn_boss() -> void:
	_state = "boss"
	_wave_t = 0.0
	var scene := _resolve_scene(_boss_id)
	if scene == null or not is_inside_tree():
		_boss_done = true
		return
	_boss_node = PoolUtil.spawn(self, "enemy_" + _boss_id, scene)
	if _boss_node == null:
		_boss_done = true
		return
	if _boss_node.has_method("setup"):
		_boss_node.call("setup", Vector2(_screen_size().x * 0.5, -80.0))
	if _boss_node.has_signal("boss_defeated"):
		_boss_node.connect("boss_defeated", _on_boss_defeated)
	emit_signal("boss_started", _boss_id)

func _on_boss_defeated(boss_id: String) -> void:
	_boss_done = true
	# Guaranteed boss drop table: 3 power-ups, one always a chance at L
	# (weapons_pickups.md: boss kill guarantees 3 drops, L 10%).
	var size := _screen_size()
	var center := Vector2(size.x * 0.5, size.y * 0.3)
	for i in range(3):
		_spawn_power_pickup(center + Vector2(float(i - 1) * 70.0, float(i % 2) * 40.0))
	emit_signal("boss_defeated", boss_id)

func _finish_level() -> void:
	_state = "done"
	var bonus := LevelDefsScript.clear_bonus(current_level, deaths, bombs_used)
	emit_signal("level_cleared", current_level, int(bonus.get("total", 0)), int(bonus.get("stars", 1)))
