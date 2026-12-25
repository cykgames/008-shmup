extends "res://Scripts/Enemy.gd"
class_name OrbiterEnemy
## orbiter (enemies.md 1.7): enters to anchor A=(spawn_x, 120) at 3.0,
## orbits 3.0 s at R=70 with tangential speed 2.0 px/tick, then dashes at
## 5.0 px/tick toward a locked player position for up to 2.0 s, then
## re-anchors at (player.x, player.y - 200) and repeats.


const RADIUS := 70.0

var _phase := "enter"
var _phase_time := 0.0
var _anchor := Vector2.ZERO
var _theta := 0.0
var _dash_vel := Vector2.ZERO

func _ready() -> void:
	super._ready()
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.texture = EnemyArt.make_texture("orbiter", EnemyArt.active_skin)

func setup(pos, dist = 1000) -> void:

	_drop_emitted = false
	position = pos
	rotation = PI
	_hp_left = maxi(1, hp)
	_age = 0.0
	_phase = "enter"
	_phase_time = 0.0
	_anchor = Vector2(pos.x, 120.0)
	_theta = 0.0
	_dash_vel = Vector2.ZERO

func _physics_process(delta: float) -> void:
	_age += delta
	if EnemyCommon.despawn_if_far(self, player, despawn_distance):
		return
	_phase_time += delta
	match _phase:
		"enter":
			position.y += 3.0
			if position.y >= _anchor.y:
				position.y = _anchor.y
				_phase = "orbit"
				_phase_time = 0.0
		"orbit":
			_theta += 2.0 / RADIUS
			position = _anchor + Vector2(cos(_theta), sin(_theta)) * RADIUS
			if _phase_time >= 3.0:
				_phase = "dash"
				_phase_time = 0.0
				if player != null and is_instance_valid(player):
					var d: Vector2 = (player as Node2D).position - position
					_dash_vel = d.normalized() * 5.0 if d.length_squared() > 0.01 else Vector2(0.0, 5.0)
				else:
					_dash_vel = Vector2(0.0, 5.0)
		"dash":
			position += _dash_vel
			if _phase_time >= 2.0 or EnemyCommon.off_screen(position, self, 40.0):
				if player != null and is_instance_valid(player):
					_anchor = Vector2(player.position.x, player.position.y - 200.0)
				else:
					_anchor = Vector2(position.x, 120.0)
				_phase = "orbit"
				_phase_time = 0.0
	if _phase != "dash" and EnemyCommon.off_screen(position, self, 40.0):
		PoolUtil.despawn(self)

func destroy() -> void:
	emit_drop(position, false)
	super.destroy()
