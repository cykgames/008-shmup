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
var _pending: Array = []  # delayed formations: {formation, wave_index, formation_index, t}
var _modifier := ""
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
	_pending.clear()
	_modifier = String(_config.get("modifier", ""))
	_apply_theme()
	_apply_hazard()
	_state = "gap"
	_gap_t = 0.5

func abort() -> void:
	_state = "idle"
	_config = {}
	_pending.clear()
	_modifier = ""
	current_wave_index = -1
	_boss_node = null

func _apply_theme() -> void:
	# Chapter faction skin drives every procedural enemy sprite + boss glow.
	EnemyArt.set_chapter(clampi(int(_config.get("chapter", 1)), 1, 10))
	var bg := get_node_or_null("../background")
	if bg == null:
		return
	if bg.has_method("apply_scene"):
		# 50 composed scenes (landmarks + palette + fog); falls back to theme.
		bg.call("apply_scene", clampi(int(_config.get("scene", 0)), 0, 49))
	elif bg.has_method("apply_theme"):
		bg.call("apply_theme", clampi(int(_config.get("theme", 0)), 0, 9))

func _apply_hazard() -> void:
	var mm := get_node_or_null("../meteor_manager")
	if mm == null:
		return
	if String(_config.get("hazard", "")) != "":
		var cap := clampi(int(_config.get("meteor_cap", 0)), 0, 50)
		if _modifier == "meteor_surge":
			cap = clampi(cap + 10, 0, 50)
		mm.set("max_meteors", cap)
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
			_process_pending(delta)
			if _wave_t >= WAVE_TIMEOUT:
				_flush_pending()
				_advance_after_wave()
			elif _pending.is_empty() and get_tree().get_nodes_in_group("enemies").is_empty():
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
	_pending.clear()
	var formations: Array = wave.get("formations", [])
	for f in range(formations.size()):
		var delay := clampf(float(formations[f].get("delay", 0.0)), 0.0, 4.0)
		if delay > 0.01:
			_pending.append({"formation": formations[f], "wave_index": wave_index, "formation_index": f, "t": delay})
		else:
			_spawn_formation(formations[f], wave_index, f)
	_state = "clear"
	_wave_t = 0.0

func _process_pending(delta: float) -> void:
	if _pending.is_empty():
		return
	var remaining: Array = []
	for entry in _pending:
		var t := float(entry.get("t", 0.0)) - delta
		if t <= 0.0:
			_spawn_formation(entry.get("formation", {}), int(entry.get("wave_index", current_wave_index)), int(entry.get("formation_index", 0)))
		else:
			var kept: Dictionary = (entry as Dictionary).duplicate()
			kept["t"] = t
			remaining.append(kept)
	_pending = remaining

func _flush_pending() -> void:
	for entry in _pending:
		_spawn_formation(entry.get("formation", {}), int(entry.get("wave_index", current_wave_index)), int(entry.get("formation_index", 0)))
	_pending.clear()

func _spawn_formation(formation: Dictionary, wave_index: int, formation_index: int) -> void:
	var enemy_id := String(formation.get("enemy", "simple"))
	var count := clampi(int(formation.get("count", 1)), 1, 12)
	var pattern := String(formation.get("pattern", "line"))
	var entry := String(formation.get("entry", "top"))
	var rng := RandomNumberGenerator.new()
	rng.seed = current_level * 7919 + wave_index * 31 + formation_index
	var size := _screen_size()
	var positions := _formation_positions(pattern, entry, count, size, rng)
	for i in range(positions.size()):
		# elite_guard levels promote each formation's leader (first slot) to an
		# elite: gold crest sprite + extra toughness.
		var elite := _modifier == "elite_guard" and i == 0
		_spawn_enemy(enemy_id, positions[i], float(formation.get("hp_mul", 1.0)), elite)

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
			for i in range(1, count):
				var step := (i + 1) / 2
				var d := Vector2(sin(deg_to_rad(25.0)), cos(deg_to_rad(25.0))) * 70.0 * float(step)
				if i % 2 == 1:
					positions.append(leader + Vector2(-d.x, d.y))
				else:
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
		"diamond":
			var offsets: Array = [Vector2(0, 0), Vector2(-80, 80), Vector2(80, 80), Vector2(0, 160),
				Vector2(-160, 160), Vector2(160, 160), Vector2(-80, 240), Vector2(80, 240), Vector2(0, 320),
				Vector2(-240, 240), Vector2(240, 240), Vector2(-160, 320), Vector2(160, 320)]
			for i in range(count):
				var off: Vector2 = offsets[i % offsets.size()]
				var ring := i / offsets.size()
				positions.append(Vector2(cx + off.x + float(ring) * 0.0, -60.0 + off.y + float(ring) * 200.0))
		"staircase":
			for i in range(count):
				positions.append(Vector2(cx - float(count - 1) * 45.0 + float(i) * 90.0, -60.0 + float(i) * 55.0))
		"arc":
			var mid := float(count - 1) * 0.5
			for i in range(count):
				var off := float(i) - mid
				var drop := 80.0 * (1.0 - pow(absf(off) / maxf(mid, 1.0), 2.0))
				positions.append(Vector2(cx + off * 80.0, -60.0 + drop))
		"escort":
			positions.append(Vector2(cx, -60.0))
			var side := 1
			for i in range(1, count):
				var row := (i + 1) / 2
				positions.append(Vector2(cx + float(side) * 90.0, -60.0 - float(row) * 110.0))
				side = -side
		"stream":
			for i in range(count):
				positions.append(Vector2(cx + sin(float(i) * 0.6) * 40.0, -60.0 - float(i) * 65.0))
		"twin_columns":
			for i in range(count):
				var x := cx - 120.0 if i % 2 == 0 else cx + 120.0
				positions.append(Vector2(x, -60.0 - float(i / 2) * 110.0))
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

## Enemy kinds whose scenes ship a legacy PNG sprite (64 px, scale 0.4,
## pre-rotated). They are re-skinned to the procedural EnemyArt texture at
## spawn so they match the other grunts and their chapter palette; the sprite
## transform is reset accordingly.
const PNG_KINDS := ["simple", "weaver", "tank"]

func _spawn_enemy(enemy_id: String, pos: Vector2, hp_mul: float, elite: bool = false) -> void:
	var scene := _resolve_scene(enemy_id)
	if scene == null or not is_inside_tree():
		return
	var node := PoolUtil.spawn(self, "enemy_" + enemy_id, scene)
	if node == null:
		return
	if elite:
		hp_mul *= 1.25
	elif _modifier == "reinforced":
		hp_mul *= 1.15
	if node.has_method("set_meta"):
		node.set_meta("hp_mul", hp_mul)
		node.set_meta("elite", elite)
	# Pooled instances only set their texture in _ready, so a level in a new
	# chapter would otherwise keep the old faction skin. Refresh it here.
	var sprite := node.get_node_or_null("sprite")
	if sprite != null and sprite is Sprite2D:
		var sp := sprite as Sprite2D
		if PNG_KINDS.has(enemy_id):
			sp.rotation = 0.0
			sp.scale = Vector2(0.62, 0.62)
		if elite:
			sp.texture = EnemyArt.make_elite_texture(enemy_id, EnemyArt.active_skin)
		else:
			sp.texture = EnemyArt.make_texture(enemy_id, EnemyArt.active_skin)
	if node.has_signal("drop_roll") and not node.is_connected("drop_roll", _on_enemy_drop):
		node.connect("drop_roll", _on_enemy_drop)
	if node.has_method("setup"):
		node.call("setup", pos)

## Enemy death drop: weighted power-up kind, spawned through the pickup_power
## pool so steady-state allocation stays zero (W6 contract).
func _on_enemy_drop(pos: Vector2, elite: bool) -> void:
	_spawn_power_pickup(pos)
	var elite_chance := 0.15
	if _modifier == "elite_guard":
		elite_chance = 0.35
	elif _modifier == "salvage_run":
		elite_chance = 0.30
	if elite and randf() < elite_chance:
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
