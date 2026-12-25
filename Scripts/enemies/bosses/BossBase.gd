extends "res://Scripts/Enemy.gd"
class_name BossBase
## Boss base (docs/design/enemies.md section 2, contract Boss contract).
## Extends the Enemy.gd contract: setup(pos, dist, appearance_k), groups,
## bullet-hit handling, destroy(). Adds:
##   * entrance: fly in from the top, stop at y ~ 25% of the screen;
##   * phase machine driven by hp thresholds (phase_thresholds, descending
##     fractions, e.g. [0.70, 0.35] -> P1 >70%, P2 35..70%, P3 <=35%);
##   * pattern firing from phase_defs() (primary + optional secondary);
##   * defeat: multi-explosion sequence, then boss_defeated(boss_id).
## Patterns are pure-ish descriptor builders (static) so headless tests can
## validate bullet counts, spreads, speeds (<= 9.0) and wall gaps (>= 96)
## without spawning anything. Bullet speed scales +0.25*(k-1) by appearance
## k, hard-capped at 9.0; hivemind P4 enrage adds +20% (also capped).

signal boss_phase_changed(phase: int)
signal boss_defeated(boss_id: String)

@export var boss_id := ""
@export var base_hp := 100
@export var accent_color := Color(1.0, 0.8, 0.2)
@export var drift_amp := 60.0
@export var drift_period := 4.0
@export var hover_y := 320.0
@export var phase_thresholds: Array[float] = [0.70, 0.35]

var _max_hp := 100
var _phase := 0
var _home_x := 360.0
var _entered := false
var _speed_bonus := 0.0
var _primary_cd := 1.0
var _secondary_cd := 2.0
var _tertiary_cd := 3.0
var _spiral_angle := 90.0
var _burst_queue: Array = []
var _dying := false
var _death_timer := 0.0
var _death_fx_timer := 0.0
var _laser_state := ""  # "", "telegraph", "sweep"
var _laser_timer := 0.0
var _laser_angle := 90.0
var _laser_start_angle := 90.0
var _laser_sweep := 50.0
var _laser_duration := 2.0
var _laser_width := 24.0
var _laser_hit_done := false

## Per-phase pattern definitions. Each entry: {"pattern": String, ...params,
## "secondary": {...} optional}. Overridden by every boss script.
func phase_defs() -> Array:
	return [{"pattern": "fan", "count": 5, "spread": 40.0, "speed": 4.0, "interval": 1.8}]

func _ready() -> void:
	super._ready()
	_apply_visual()

func _apply_visual() -> void:
	var sprite := get_node_or_null("sprite")
	if sprite != null and boss_id != "":
		sprite.texture = EnemyArt.make_boss_texture(boss_id, accent_color, EnemyArt.active_skin)

func setup(pos, dist = 1000, appearance_k: int = 1) -> void:

	_drop_emitted = false
	position = pos
	rotation = PI
	_home_x = pos.x
	_max_hp = int(round(float(base_hp) * (1.0 + 0.35 * float(maxi(1, appearance_k) - 1))))
	hp = _max_hp
	_hp_left = _max_hp
	_age = 0.0
	_phase = 0
	_entered = false
	_speed_bonus = 0.25 * float(maxi(1, appearance_k) - 1)
	_primary_cd = 1.0
	_secondary_cd = 2.0
	_tertiary_cd = 3.0
	_spiral_angle = 90.0
	_burst_queue.clear()
	_dying = false
	_death_timer = 0.0
	_laser_state = ""
	_apply_visual()

func _physics_process(delta: float) -> void:
	_age += delta
	if _dying:
		_death_timer += delta
		_death_fx_timer -= delta
		if _death_fx_timer <= 0.0:
			_death_fx_timer = 0.15
			var fx := PoolUtil.spawn_fx(self, "explosion", explosion)
			if fx != null:
				fx.call("setup", position + Vector2(randf_range(-40.0, 40.0), randf_range(-30.0, 30.0)))
		if _death_timer >= 1.2:
			emit_signal("boss_defeated", boss_id)
			PoolUtil.despawn(self)
		return
	if not _entered:
		position.y += 2.0
		if position.y >= hover_y:
			position.y = hover_y
			_entered = true
		return
	position.x = _home_x + sin(_age * TAU / maxf(drift_period, 0.1)) * drift_amp
	_update_phase()
	_process_burst_queue(delta)
	if _laser_state != "":
		_process_laser(delta)
		return
	_primary_cd -= delta
	if _primary_cd <= 0.0:
		var defs := phase_defs()
		if _phase < defs.size():
			_primary_cd = float(defs[_phase].get("interval_fire", defs[_phase].get("interval", 2.0)))
			_execute_pattern(defs[_phase], false)
		else:
			_primary_cd = 2.0
	_secondary_cd -= delta
	if _secondary_cd <= 0.0:
		var defs2 := phase_defs()
		if _phase < defs2.size() and defs2[_phase].has("secondary"):
			var sec: Dictionary = defs2[_phase]["secondary"]
			_secondary_cd = float(sec.get("interval_fire", sec.get("interval", 4.0)))
			_execute_pattern(sec, true)
		else:
			_secondary_cd = 2.0
	_tertiary_cd -= delta
	if _tertiary_cd <= 0.0:
		var defs3 := phase_defs()
		if _phase < defs3.size() and defs3[_phase].has("tertiary"):
			var ter: Dictionary = defs3[_phase]["tertiary"]
			_tertiary_cd = float(ter.get("interval_fire", ter.get("interval", 4.0)))
			_execute_pattern(ter, true)
		else:
			_tertiary_cd = 3.0

func _update_phase() -> void:
	var frac := float(_hp_left) / float(maxi(1, _max_hp))
	var new_phase := 0
	for t in phase_thresholds:
		if frac <= t:
			new_phase += 1
	if new_phase != _phase:
		_phase = new_phase
		_primary_cd = 0.5
		emit_signal("boss_phase_changed", _phase)

func _scaled_speed(raw: float) -> float:
	var s := raw + _speed_bonus
	if _phase >= phase_thresholds.size() and boss_id == "boss_hivemind":
		s *= 1.2
	return minf(s, 9.0)

func _aim_deg() -> float:
	if player != null and is_instance_valid(player):
		return EnemyCommon.aim_angle_deg(position, player.position)
	return 90.0

func _damage_for_phase() -> int:
	match boss_id:
		"boss_hornet", "boss_warden", "boss_goliath":
			return 5
		"boss_tempest", "boss_tyrant", "boss_frost":
			return 7
		"boss_magma", "boss_leviathan", "boss_neon":
			return 8
		"boss_hivemind":
			return 10
	return 5

func _execute_pattern(def: Dictionary, _secondary: bool) -> void:
	match String(def.get("pattern", "fan")):
		"fan":
			var aim := _aim_deg()
			if def.has("mirror_offset"):
				aim += float(def["mirror_offset"]) if int(_age) % 2 == 0 else -float(def["mirror_offset"])
			for d in fan_descriptors(int(def.get("count", 5)), float(def.get("spread", 40.0)),
					_scaled_speed(float(def.get("speed", 4.0))), aim, _damage_for_phase(), accent_color):
				_spawn_bullet(d)
		"spiral":
			var arms := int(def.get("arms", 2))
			var step := float(def.get("step", 4.0))
			for d in spiral_descriptors(arms, step, _scaled_speed(float(def.get("speed", 4.0))),
					_spiral_angle, _damage_for_phase(), accent_color):
				_spawn_bullet(d)
			_spiral_angle += step * float(arms)
		"aimed_burst":
			var aim := _aim_deg()
			for d in aimed_burst_descriptors(int(def.get("count", 3)), float(def.get("interval", 0.15)),
					_scaled_speed(float(def.get("speed", 5.5))), aim, _damage_for_phase(), accent_color):
				_burst_queue.append(d)
		"wall_with_gap":
			var vs := EnemyCommon.viewport_size(self)
			var gap_center := float(def.get("gap_center", vs.x * 0.5))
			if def.has("gap_drift"):
				gap_center += sin(_age * TAU / float(def.get("gap_period", 6.0))) * float(def["gap_drift"])
			for d in wall_descriptors(float(def.get("gap", 96.0)), float(def.get("spacing", 24.0)),
					_scaled_speed(float(def.get("speed", 4.0))), gap_center, vs.x,
					_damage_for_phase(), accent_color):
				_spawn_bullet(d)
		"laser_sweep":
			_laser_state = "telegraph"
			_laser_timer = 1.0
			_laser_sweep = float(def.get("sweep", 50.0))
			_laser_start_angle = _aim_deg() - _laser_sweep * 0.5
			_laser_angle = _laser_start_angle
			_laser_duration = float(def.get("duration", 2.5))
			_laser_width = float(def.get("beam_width", 24.0))
			_laser_hit_done = false
			queue_redraw()
		"summon":
			var desc := summon_descriptor(String(def.get("enemy", "kamikaze")),
				int(def.get("count", 2)), int(def.get("max_live", 4)))
			_do_summon(desc)

func _spawn_bullet(d: Dictionary) -> void:
	var pos := position
	if d.has("x"):
		pos = Vector2(float(d["x"]), position.y + 30.0)
	EnemyCommon.fire_bullet(self, pos, float(d.get("angle", 90.0)), float(d.get("speed", 4.0)),
		int(d.get("damage", 5)), d.get("color", accent_color))

func _process_burst_queue(delta: float) -> void:
	for i in range(_burst_queue.size() - 1, -1, -1):
		var d: Dictionary = _burst_queue[i]
		d["delay"] = float(d.get("delay", 0.0)) - delta
		if float(d["delay"]) <= 0.0:
			_burst_queue.remove_at(i)
			_spawn_bullet(d)

func _process_laser(delta: float) -> void:
	_laser_timer -= delta
	if _laser_state == "telegraph":
		if _laser_timer <= 0.0:
			_laser_state = "sweep"
			_laser_timer = _laser_duration
			_laser_hit_done = false
	elif _laser_state == "sweep":
		var t := 1.0 - clampf(_laser_timer / maxf(_laser_duration, 0.01), 0.0, 1.0)
		_laser_angle = _laser_start_angle + _laser_sweep * t
		if not _laser_hit_done and player != null and is_instance_valid(player):
			var to_p: Vector2 = (player as Node2D).position - position
			var beam_dir: Vector2 = Vector2.RIGHT.rotated(deg_to_rad(_laser_angle))
			var along: float = to_p.dot(beam_dir)
			if along > 0.0 and absf(to_p.cross(beam_dir)) <= _laser_width * 0.5:
				player.add_health(-_damage_for_phase())
				_laser_hit_done = true
		if _laser_timer <= 0.0:
			_laser_state = ""
			_primary_cd = 1.0
	queue_redraw()

func _draw() -> void:
	if _laser_state == "telegraph":
		var dir := Vector2.RIGHT.rotated(deg_to_rad(_laser_angle))
		draw_line(Vector2.ZERO, dir * 900.0, Color(1, 0.3, 0.3, 0.6), 1.0)
	elif _laser_state == "sweep":
		var dir := Vector2.RIGHT.rotated(deg_to_rad(_laser_angle))
		draw_line(Vector2.ZERO, dir * 900.0, accent_color, _laser_width)

func _do_summon(desc: Dictionary) -> void:
	var enemy_id := String(desc.get("enemy", ""))
	var scene := EnemyRegistry.scene_for(enemy_id)
	if scene == null and enemy_id == "mine":
		scene = preload("res://Scenes/enemies/mine.tscn")
	if scene == null:
		return
	var live := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self:
			live += 1
	for i in range(int(desc.get("count", 1))):
		if live >= int(desc.get("max_live", 4)):
			break
		var node := PoolUtil.spawn(self, "enemy_" + enemy_id, scene)
		if node != null:
			node.call("setup", position + Vector2(randf_range(-60.0, 60.0), 40.0))
			live += 1

func _on_enemy_body_entered(body: Node) -> void:
	if _dying or not PoolUtil.is_live(self):
		return
	if body is Bullet:
		_hp_left -= 1
		if _hp_left <= 0:
			_start_defeat()
			return
		_spawn_spark()
		_update_phase()
	elif body is Player:
		if player != null and is_instance_valid(player):
			player.add_health(-10)

func _start_defeat() -> void:
	_dying = true
	_death_timer = 0.0
	_death_fx_timer = 0.0
	_laser_state = ""
	if player != null and is_instance_valid(player):
		player.add_score(points)
	emit_drop(position, true)

func destroy() -> void:
	if _dying:
		return
	_start_defeat()

# ------------------------------------------------------------------ descriptors
# Pure pattern builders: return Arrays of Dictionaries describing bullet
# spawns. Keys: angle (deg, 0=+X, 90=+Y), speed (px/tick, <= 9.0), damage,
# color; aimed_burst adds delay; wall adds x. Tests validate these directly.

static func fan_descriptors(count: int, spread_deg: float, speed: float,
		aim_deg: float, dmg: int, color: Color) -> Array:
	var out: Array = []
	var s := minf(speed, 9.0)
	for i in range(maxi(1, count)):
		var off := 0.0
		if count > 1:
			off = -spread_deg * 0.5 + spread_deg * float(i) / float(count - 1)
		out.append({"angle": aim_deg + off, "speed": s, "damage": dmg, "color": color})
	return out

static func spiral_descriptors(arms: int, step_deg: float, speed: float,
		base_deg: float, dmg: int, color: Color) -> Array:
	var out: Array = []
	var s := minf(speed, 9.0)
	for i in range(maxi(1, arms)):
		out.append({"angle": base_deg + float(i) * 360.0 / float(maxi(1, arms)),
			"speed": s, "damage": dmg, "color": color})
	return out

static func aimed_burst_descriptors(count: int, interval: float, speed: float,
		aim_deg: float, dmg: int, color: Color) -> Array:
	var out: Array = []
	var s := minf(speed, 9.0)
	for i in range(maxi(1, count)):
		out.append({"angle": aim_deg, "speed": s, "damage": dmg, "color": color,
			"delay": float(i) * interval})
	return out

static func wall_descriptors(gap_px: float, spacing: float, speed: float,
		gap_center_x: float, width: float, dmg: int, color: Color) -> Array:
	var out: Array = []
	var s := minf(speed, 9.0)
	var x := spacing * 0.5
	while x < width:
		if absf(x - gap_center_x) > gap_px * 0.5:
			out.append({"x": x, "angle": 90.0, "speed": s, "damage": dmg, "color": color})
		x += spacing
	return out

static func laser_descriptor(angle_deg: float, duration: float, beam_width: float,
		color: Color) -> Dictionary:
	return {"pattern": "laser_sweep", "angle": angle_deg, "duration": duration,
		"beam_width": beam_width, "telegraph": 1.0, "color": color}

static func summon_descriptor(enemy_id: String, count: int, max_live: int) -> Dictionary:
	return {"pattern": "summon", "enemy": enemy_id, "count": count, "max_live": max_live}
