extends "res://Scripts/Enemy.gd"
class_name TurretEnemy
## turret (enemies.md 1.11): HP 5, 45 pts. Enters at 3.0, stops at a seeded
## random y in [80, 200], then anchored. Fires a 3-shot spread (-15/0/+15
## deg around aim, speed 5.5, dmg 6, #FF6464) every 3.0 s. Elite drops.


const BULLET_COLOR := Color(1.0, 0x64 / 255.0, 0x64 / 255.0)

var _target_y := 140.0
var _anchored := false
var _fire_timer := 3.0

func _ready() -> void:
	super._ready()
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.texture = EnemyArt.make_texture("turret", EnemyArt.active_skin)

func setup(pos, dist = 1000) -> void:

	_drop_emitted = false
	position = pos
	rotation = PI
	_hp_left = maxi(1, hp)
	_age = 0.0
	_target_y = randf_range(80.0, 200.0)
	_anchored = false
	_fire_timer = 3.0

func _physics_process(delta: float) -> void:
	_age += delta
	if EnemyCommon.despawn_if_far(self, player, despawn_distance):
		return
	if not _anchored:
		position.y += 3.0
		if position.y >= _target_y:
			position.y = _target_y
			_anchored = true
	else:
		_fire_timer -= delta
		var sprite := get_node_or_null("sprite")
		if sprite != null:
			sprite.modulate = Color(2.0, 0.7, 0.7) if _fire_timer <= 0.3 else Color.WHITE
		if _fire_timer <= 0.0:
			_fire_timer = 3.0
			if player != null and is_instance_valid(player):
				var aim := EnemyCommon.aim_angle_deg(position, player.position)
				for off in [-15.0, 0.0, 15.0]:
					EnemyCommon.fire_bullet(self, position, aim + off, 5.5, 6, BULLET_COLOR)

func destroy() -> void:
	emit_drop(position, true)
	super.destroy()
