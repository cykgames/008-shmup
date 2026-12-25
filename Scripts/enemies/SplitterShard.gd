extends "res://Scripts/Enemy.gd"
class_name SplitterShardEnemy
## splitter_shard (enemies.md 1.8): HP 1, 10 pts, 20 px. Straight descent
## along the velocity handed in by the parent splitter (speed 3.5).

var _vel := Vector2(0.0, 3.5)

func _ready() -> void:
	super._ready()
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.texture = EnemyArt.make_texture("splitter_shard", EnemyArt.active_skin)

func setup(pos, dist = 1000, vel: Vector2 = Vector2(0.0, 3.5)) -> void:

	_drop_emitted = false
	position = pos
	_hp_left = maxi(1, hp)
	_age = 0.0
	_vel = vel
	if _vel.length_squared() > 0.01:
		rotation = _vel.angle() + PI / 2.0

func _physics_process(delta: float) -> void:
	_age += delta
	if EnemyCommon.despawn_if_far(self, player, despawn_distance):
		return
	position += _vel
	if EnemyCommon.off_screen(position, self, 40.0):
		PoolUtil.despawn(self)
