extends "res://Scripts/Enemy.gd"
class_name KamikazeEnemy
## kamikaze (enemies.md 1.6): homing with turn-rate limit 2.5 deg/tick,
## speed 4.5 px/tick. Contact damage handled by the base body_entered path
## (10 dmg + self-destroy). Pulse scale 1.0..1.15, period 0.5 s.


var _heading := PI / 2.0

func _ready() -> void:
	super._ready()
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.texture = EnemyArt.make_texture("kamikaze", EnemyArt.active_skin)

func setup(pos, dist = 1000) -> void:

	_drop_emitted = false
	position = pos
	_hp_left = maxi(1, hp)
	_age = 0.0
	_heading = PI / 2.0
	if player != null and is_instance_valid(player):
		_heading = (player.position - position).angle()

func _physics_process(delta: float) -> void:
	_age += delta
	if EnemyCommon.despawn_if_far(self, player, despawn_distance):
		return
	if player != null and is_instance_valid(player):
		var desired: float = ((player as Node2D).position - position).angle()
		var diff := wrapf(desired - _heading, -PI, PI)
		var max_turn := deg_to_rad(2.5)
		_heading += clampf(diff, -max_turn, max_turn)
	position += Vector2.RIGHT.rotated(_heading) * 4.5
	rotation = _heading + PI / 2.0
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		var s := 1.075 + 0.075 * sin(_age * TAU / 0.5)
		sprite.scale = Vector2(s, s)
	if EnemyCommon.off_screen(position, self, 40.0):
		PoolUtil.despawn(self)

func destroy() -> void:
	emit_drop(position, false)
	super.destroy()
