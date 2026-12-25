extends "res://Scripts/Enemy.gd"
class_name DiverEnemy
## diver (enemies.md 1.4): descends at 3.0 px/tick; at age >= 1.5 s or
## y > 0.55*H locks the player position once, then accelerates toward the
## lock at 0.12 px/tick^2, clamped to 5.0 px/tick. No re-lock.


var _locked := false
var _p_lock := Vector2.ZERO
var _vel := Vector2(0.0, 3.0)

func _ready() -> void:
	super._ready()
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.texture = EnemyArt.make_texture("diver", EnemyArt.active_skin)

func setup(pos, dist = 1000) -> void:

	_drop_emitted = false
	position = pos
	rotation = PI
	_hp_left = maxi(1, hp)
	_age = 0.0
	_locked = false
	_p_lock = Vector2.ZERO
	_vel = Vector2(0.0, 3.0)

func _physics_process(delta: float) -> void:
	_age += delta
	if EnemyCommon.despawn_if_far(self, player, despawn_distance):
		return
	var vs := EnemyCommon.viewport_size(self)
	if not _locked:
		position += Vector2(0.0, 3.0)
		if _age >= 1.5 or position.y > 0.55 * vs.y:
			if player != null and is_instance_valid(player):
				_p_lock = player.position
				_locked = true
	else:
		var to_lock := _p_lock - position
		if to_lock.length_squared() > 0.01:
			_vel += to_lock.normalized() * 0.12
		if _vel.length() > 5.0:
			_vel = _vel.normalized() * 5.0
		position += _vel
		if _vel.length_squared() > 0.01:
			rotation = _vel.angle() + PI / 2.0
	if EnemyCommon.off_screen(position, self, 40.0):
		PoolUtil.despawn(self)

func destroy() -> void:
	emit_drop(position, false)
	super.destroy()
