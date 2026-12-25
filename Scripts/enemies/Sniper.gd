extends "res://Scripts/Enemy.gd"
class_name SniperEnemy
## sniper (enemies.md 1.5): descends at 3.0 until y <= H/3, then holds with
## lateral drift x += sin(age*TAU/3.0)*0.7 px/tick. Fires an aimed bullet
## (speed 6.0, dmg 8, #B46EE8) every 2.5 s; 0.6 s telegraph flash.


const BULLET_COLOR := Color(0xB4 / 255.0, 0x6E / 255.0, 0xE8 / 255.0)

var _fire_timer := 2.5
var _holding := false

func _ready() -> void:
	super._ready()
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.texture = EnemyArt.make_texture("sniper", EnemyArt.active_skin)

func setup(pos, dist = 1000) -> void:

	_drop_emitted = false
	position = pos
	rotation = PI
	_hp_left = maxi(1, hp)
	_age = 0.0
	_fire_timer = 2.5
	_holding = false

func _physics_process(delta: float) -> void:
	_age += delta
	if EnemyCommon.despawn_if_far(self, player, despawn_distance):
		return
	var vs := EnemyCommon.viewport_size(self)
	if not _holding:
		position.y += 3.0
		if position.y >= vs.y / 3.0:
			_holding = true
	else:
		position.x += sin(_age * TAU / 3.0) * 0.7
		_fire_timer -= delta
		var sprite := get_node_or_null("sprite")
		if sprite != null:
			sprite.modulate = Color(2.0, 2.0, 2.0) if _fire_timer <= 0.6 else Color.WHITE
		if _fire_timer <= 0.0:
			_fire_timer = 2.5
			if player != null and is_instance_valid(player):
				var ang := EnemyCommon.aim_angle_deg(position, player.position)
				EnemyCommon.fire_bullet(self, position, ang, 6.0, 8, BULLET_COLOR)
	if EnemyCommon.off_screen(position, self, 40.0):
		PoolUtil.despawn(self)

func destroy() -> void:
	emit_drop(position, false)
	super.destroy()
