class_name WeaponSystem
extends Node
## WeaponSystem: child of the player (wired by the parent). Owns cadence,
## energy cost, bullet spawning, homing steering, wave range decay, plasma
## fuse/AoE bookkeeping and bombs. All numbers come from WeaponDefs.
##
## Homing approach (headless-testable, no Bullet.gd changes beyond pierce):
## spawned homing bullets are tracked in `_homing` and steered here in
## _physics_process via BulletPattern.homing_step; the bullet itself only
## moves along its own -Y axis, so steering = rewriting `rotation` + `speed`.
## Wave range decay and plasma fuse are likewise tracked here.
##
## Plasma AoE deviation: Enemy.gd exposes no public damage method
## (no take_damage / _on_bullet_hit; _hp_left is private and must not be
## touched, and Enemy.gd is owned by another worker). _apply_damage()
## therefore only damages via take_damage / _on_bullet_hit when present;
## until the Enemy HP migration lands, plasma falls back to pierce 0 with
## high direct damage (the bullet contact path still applies). Bomb uses
## the public destroy()/explode() screen-clear path instead.

signal fired(weapon_id: String, power: int)

@export var bullet_scene: PackedScene

var weapon_id := "vulcan"
var power := 1 # 1..5
var bombs := 3

var _cooldown := 0.0
var _homing: Array = [] # {node, turn_dps, speed_px_s, max_speed, accel, age}
var _waves: Array = [] # {node, traveled, range_px, start_speed}
var _plasma: Array = [] # {node, age, fuse, radius, aoe_damage, detonated}

const BOMB_ENEMY_DAMAGE := 60
const BOMB_METEOR_DAMAGE := 40
const HOMING_RANGE := 900.0
const PLASMA_FUSE := 1.6
const MUZZLE_OFFSET := 22.0

func _ready() -> void:
	if bullet_scene == null and ResourceLoader.exists("res://Scenes/player_bullet.tscn"):
		bullet_scene = load("res://Scenes/player_bullet.tscn")

func upgrade_power() -> void:
	power = mini(5, power + 1)

func downgrade_power() -> void:
	power = maxi(1, power - 1)

func set_weapon(id: String) -> void:
	if WeaponDefs.def(id).is_empty():
		return
	weapon_id = id

func _player() -> Node:
	var p := get_parent()
	return p if p != null and is_instance_valid(p) else null

func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_update_homing(delta)
	_update_waves(delta)
	_update_plasma(delta)

func try_fire() -> bool:
	if _cooldown > 0.0:
		return false
	var spec := WeaponDefs.power_spec(weapon_id, power)
	if spec.is_empty():
		return false
	var player := _player()
	if player == null:
		return false
	var cost: int = int(spec["energy_cost"])
	# Energy gate: reuse the player's energy API. Insufficient energy returns
	# false without consuming; the player's overheat logic runs on its side.
	if "energy" in player and int(player.energy) < cost:
		return false
	if bullet_scene == null:
		return false
	var shots: int = int(spec["shots"])
	var offsets: Array = spec["lateral_offsets"]
	var fan: Array = BulletPattern.fan_offsets(shots, float(spec["spread_deg"]))
	var forward := Vector2(0, -1).rotated(float(player.rotation))
	var right := Vector2(1, 0).rotated(float(player.rotation))
	var spawned := 0
	for i in range(shots):
		var lateral: float = float(offsets[i % offsets.size()]) if not offsets.is_empty() else 0.0
		var pos: Vector2 = player.position + forward * MUZZLE_OFFSET + right * lateral
		var rot: float = float(player.rotation) + deg_to_rad(float(fan[i]))
		var key := "bullet"
		if weapon_id == "laser":
			key = "bullet_laser"
		elif weapon_id == "homing":
			key = "bullet_missile"
		var bullet := PoolUtil.spawn(self, key, bullet_scene)
		if bullet == null:
			continue
		bullet.call("setup", pos, rot, 0, int(spec["pierce"]), int(spec["damage"]))
		if "speed" in bullet:
			bullet.speed = float(spec["speed"]) / 60.0
		_style_bullet(bullet, spec)
		_track_special(bullet, spec)
		spawned += 1
	if spawned == 0:
		return false
	_cooldown = float(spec["interval"])
	if player.has_method("add_energy"):
		player.call("add_energy", -cost)
		var timer := player.get_node_or_null("energy_timer")
		if timer != null and timer.has_method("start"):
			timer.start()
	emit_signal("fired", weapon_id, power)
	return true

func _style_bullet(bullet: Node, spec: Dictionary) -> void:
	var d := WeaponDefs.def(weapon_id)
	if d.is_empty():
		return
	var color: Color = d["color"]
	if bullet is CanvasItem:
		(bullet as CanvasItem).modulate = color
	var sprite := bullet.get_node_or_null("sprite")
	if sprite != null and sprite is CanvasItem:
		(sprite as CanvasItem).modulate = color
		if weapon_id == "laser":
			sprite.scale = Vector2(0.4, 1.6) # stretched beam quad
		elif weapon_id == "wave":
			sprite.scale = Vector2(0.6, 1.2)
		elif weapon_id == "plasma":
			sprite.scale = Vector2(0.6, 0.6)
	var glow := bullet.get_node_or_null("glow")
	if glow != null and glow is CanvasItem:
		(glow as CanvasItem).modulate = Color(color.r, color.g, color.b, 0.55)

func _track_special(bullet: Node, spec: Dictionary) -> void:
	match weapon_id:
		"homing":
			_homing.append({"node": bullet, "turn_dps": float(spec["turn_dps"]),
				"speed": float(spec["speed"]), "max_speed": float(spec["max_speed"]),
				"accel": float(spec["accel"]), "age": 0.0})
		"wave":
			_waves.append({"node": bullet, "traveled": 0.0,
				"range_px": float(spec["range_px"]), "start_speed": float(spec["speed"])})
		"plasma":
			_plasma.append({"node": bullet, "age": 0.0, "fuse": PLASMA_FUSE,
				"radius": float(spec["aoe_radius"]), "aoe_damage": int(spec["aoe_damage"]),
				"detonated": false})

func _nearest_target(from: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d := HOMING_RANGE * HOMING_RANGE
	for group in ["aim_targets", "enemies"]:
		for t in get_tree().get_nodes_in_group(group):
			if not (t is Node2D) or not is_instance_valid(t):
				continue
			var d := from.distance_squared_to((t as Node2D).position)
			if d < best_d:
				best_d = d
				best = t
	return best

func _update_homing(delta: float) -> void:
	for i in range(_homing.size() - 1, -1, -1):
		var rec: Dictionary = _homing[i]
		var b: Node = rec["node"]
		if not is_instance_valid(b) or not b.is_inside_tree() or not PoolUtil.is_live(b):
			_homing.remove_at(i)
			continue
		rec["age"] = float(rec["age"]) + delta
		rec["speed"] = minf(float(rec["max_speed"]), float(rec["speed"]) + float(rec["accel"]) * delta)
		if "speed" in b:
			b.speed = float(rec["speed"]) / 60.0
		var target := _nearest_target(b.position)
		if target != null:
			var desired: Vector2 = (target.position - b.position).normalized()
			var current := Vector2(0, -1).rotated(float(b.rotation))
			var stepped := BulletPattern.homing_step(current, desired, float(rec["turn_dps"]), delta)
			b.rotation = stepped.angle() + PI / 2.0
		elif float(rec["age"]) > 0.4:
			PoolUtil.despawn(b)
			_homing.remove_at(i)

func _update_waves(delta: float) -> void:
	for i in range(_waves.size() - 1, -1, -1):
		var rec: Dictionary = _waves[i]
		var b: Node = rec["node"]
		if not is_instance_valid(b) or not b.is_inside_tree() or not PoolUtil.is_live(b):
			_waves.remove_at(i)
			continue
		var step: float = float(b.speed) * 60.0 * delta if "speed" in b else 0.0
		rec["traveled"] = float(rec["traveled"]) + step
		var frac := clampf(float(rec["traveled"]) / maxf(float(rec["range_px"]), 1.0), 0.0, 1.0)
		if "speed" in b:
			b.speed = float(rec["start_speed"]) * (1.0 - frac) / 60.0
		if frac >= 1.0:
			PoolUtil.despawn(b)
			_waves.remove_at(i)

func _update_plasma(delta: float) -> void:
	for i in range(_plasma.size() - 1, -1, -1):
		var rec: Dictionary = _plasma[i]
		var b: Node = rec["node"]
		if not is_instance_valid(b) or not b.is_inside_tree() or not PoolUtil.is_live(b):
			if not bool(rec["detonated"]):
				_detonate_plasma(rec, b)
			_plasma.remove_at(i)
			continue
		rec["age"] = float(rec["age"]) + delta
		if float(rec["age"]) >= float(rec["fuse"]):
			_detonate_plasma(rec, b)
			PoolUtil.despawn(b)
			_plasma.remove_at(i)

func _detonate_plasma(rec: Dictionary, bullet: Node) -> void:
	rec["detonated"] = true
	var origin: Vector2 = bullet.position if is_instance_valid(bullet) else Vector2.ZERO
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node2D and (e as Node2D).position.distance_to(origin) <= float(rec["radius"]):
			_apply_damage(e, int(rec["aoe_damage"]), false)

## Damage via a public method only. `screen_clear` (bomb) may fall back to
## destroy()/explode() since those are the public kill paths; AoE may not.
func _apply_damage(node: Node, dmg: int, screen_clear: bool) -> void:
	if not is_instance_valid(node):
		return
	if node.has_method("take_damage"):
		node.call("take_damage", dmg)
	elif node.has_method("_on_bullet_hit"):
		node.call("_on_bullet_hit", dmg)
	elif screen_clear and node.has_method("destroy"):
		node.call("destroy")
	elif screen_clear and node.has_method("explode"):
		node.call("explode")

func use_bomb() -> bool:
	if bombs <= 0:
		return false
	var enemies := get_tree().get_nodes_in_group("enemies")
	var meteors := get_tree().get_nodes_in_group("meteors")
	if meteors.is_empty():
		# Meteors join aim_targets but have no "meteors" group in this build.
		for t in get_tree().get_nodes_in_group("aim_targets"):
			if not enemies.has(t):
				meteors.append(t)
	if enemies.is_empty() and meteors.is_empty():
		return false
	bombs -= 1
	for e in enemies:
		_apply_damage(e, BOMB_ENEMY_DAMAGE, true)
	for m in meteors:
		_apply_damage(m, BOMB_METEOR_DAMAGE, true)
	var fx := get_node_or_null("/root/VisualFx")
	if fx != null and fx.has_method("flash"):
		fx.call("flash", Color(1, 1, 1), 0.8, 3.0)
	PoolUtil.shake(self, 26.0)
	if DisplayServer.get_name() != "headless" and is_inside_tree():
		Engine.time_scale = 0.3
		get_tree().create_timer(0.3, true, false, true).timeout.connect(
			func() -> void: Engine.time_scale = 1.0)
	return true
