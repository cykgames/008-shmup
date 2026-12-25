extends "res://Scripts/Enemy.gd"
class_name CarrierEnemy
## carrier (enemies.md 1.12): HP 6, 80 pts, speed 1.2. Descends to y ~ 100,
## holds, lateral x += sin(age*TAU/5.0)*0.53 px/tick. Spawns 2 simple
## drones every 6.0 s (staggered 0.3 s), max 4 live drones. Elite drops.


const DRONE_SCENE: PackedScene = preload("res://Scenes/enemies/simple_enemy.tscn")

var _spawn_timer := 6.0
var _pending_second := -1.0

func _ready() -> void:
	super._ready()
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.texture = EnemyArt.make_texture("carrier", EnemyArt.active_skin)

func setup(pos, dist = 1000) -> void:

	_drop_emitted = false
	position = pos
	rotation = PI
	_hp_left = maxi(1, hp)
	_age = 0.0
	_spawn_timer = 6.0
	_pending_second = -1.0

func _live_drones() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e.has_meta("carrier_drone"):
			n += 1
	return n

func _spawn_drone(side: float) -> void:
	if _live_drones() >= 4:
		return
	var drone := PoolUtil.spawn(self, "enemy_simple", DRONE_SCENE)
	if drone != null:
		drone.set_meta("carrier_drone", true)
		drone.call("setup", position + Vector2(24.0 * side, 10.0))

func _physics_process(delta: float) -> void:
	_age += delta
	if EnemyCommon.despawn_if_far(self, player, despawn_distance):
		return
	if position.y < 100.0:
		position.y += 1.2
	else:
		position.x += sin(_age * TAU / 5.0) * 0.53
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_timer = 6.0
			_spawn_drone(-1.0)
			_pending_second = 0.3
		if _pending_second >= 0.0:
			_pending_second -= delta
			if _pending_second < 0.0:
				_spawn_drone(1.0)
	if EnemyCommon.off_screen(position, self, 40.0):
		PoolUtil.despawn(self)

func destroy() -> void:
	emit_drop(position, true)
	super.destroy()
