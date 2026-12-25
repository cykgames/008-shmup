extends "res://Scripts/Enemy.gd"
class_name LancerEnemy
## lancer (enemies.md 1.14): HP 2, 30 pts. Enters from left/right edge at
## y = rand(100, 0.6*H), decelerates to a stop over 0.8 s (telegraph: red
## flash 3 Hz), then dashes horizontally at 5.0 px/tick across the screen.
## No second dash; despawns off the opposite edge.


var _phase := "enter"
var _phase_time := 0.0
var _dir := 1.0
var _enter_vel := 3.0

func _ready() -> void:
	super._ready()
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.texture = EnemyArt.make_texture("lancer", EnemyArt.active_skin)

func setup(pos, dist = 1000) -> void:

	_drop_emitted = false
	position = pos
	_hp_left = maxi(1, hp)
	_age = 0.0
	_phase = "enter"
	_phase_time = 0.0
	_dir = 1.0 if pos.x < EnemyCommon.viewport_size(self).x * 0.5 else -1.0
	_enter_vel = 3.0
	rotation = PI / 2.0 * _dir

func _physics_process(delta: float) -> void:
	_age += delta
	_phase_time += delta
	match _phase:
		"enter":
			_enter_vel = maxf(0.0, 3.0 * (1.0 - _phase_time / 0.8))
			position.x += _dir * _enter_vel
			var sprite := get_node_or_null("sprite")
			if sprite != null:
				sprite.modulate = Color(2.0, 0.5, 0.5) if int(_age * 6.0) % 2 == 0 else Color.WHITE
			if _phase_time >= 0.8:
				_phase = "dash"
				_phase_time = 0.0
		"dash":
			position.x += _dir * 5.0
			if EnemyCommon.off_screen(position, self, 40.0):
				PoolUtil.despawn(self)
				return
	if EnemyCommon.despawn_if_far(self, player, despawn_distance):
		return

func destroy() -> void:
	emit_drop(position, false)
	super.destroy()
