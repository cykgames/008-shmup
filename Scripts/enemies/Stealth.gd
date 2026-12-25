extends "res://Scripts/Enemy.gd"
class_name StealthEnemy
## stealth (enemies.md 1.13): HP 2, 55 pts, speed 2.0. 3.0 s blink cycle:
## visible 1.8 s (moves toward player) / blinked 1.2 s (removed from
## aim_targets, collision disabled, alpha 0.15 shimmer). On blink-in it
## reappears at player.pos + random offset <= 150 px, clamped on-screen.
## 0.3 s alpha-fade telegraph before blink-out.


var _cycle := 0.0
var _blinked := false

func _ready() -> void:
	super._ready()
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.texture = EnemyArt.make_texture("stealth", EnemyArt.active_skin)

func setup(pos, dist = 1000) -> void:

	_drop_emitted = false
	position = pos
	rotation = PI
	_hp_left = maxi(1, hp)
	_age = 0.0
	_cycle = 0.0
	_blinked = false
	_set_collision(true)

func _set_collision(on: bool) -> void:
	set_deferred("collision_layer", 2 if on else 0)
	set_deferred("collision_mask", 1 if on else 0)
	set_deferred("contact_monitor", on)

func _physics_process(delta: float) -> void:
	_age += delta
	_cycle += delta
	if _cycle >= 3.0:
		_cycle -= 3.0
		_blinked = not _blinked
		if _blinked:
			remove_from_group("aim_targets")
			_set_collision(false)
		else:
			add_to_group("aim_targets")
			_set_collision(true)
			if player != null and is_instance_valid(player):
				var off := Vector2(randf_range(-150.0, 150.0), randf_range(-150.0, 150.0))
				if off.length() > 150.0:
					off = off.normalized() * 150.0
				var vs := EnemyCommon.viewport_size(self)
				position = Vector2(clampf(player.position.x + off.x, 20.0, vs.x - 20.0),
					clampf(player.position.y + off.y, 20.0, vs.y - 20.0))
	var sprite := get_node_or_null("sprite")
	if _blinked:
		if sprite != null:
			sprite.modulate = Color(1, 1, 1, 0.15)
		return
	if _cycle >= 1.5 and sprite != null:
		sprite.modulate = Color(1, 1, 1, clampf(1.0 - (_cycle - 1.5) / 0.3, 0.15, 1.0))
	elif sprite != null:
		sprite.modulate = Color.WHITE
	if EnemyCommon.despawn_if_far(self, player, despawn_distance):
		return
	if player != null and is_instance_valid(player):
		var d: Vector2 = (player as Node2D).position - position
		if d.length_squared() > 0.01:
			position += d.normalized() * 2.0
			rotation = d.angle() + PI / 2.0
	if EnemyCommon.off_screen(position, self, 40.0):
		PoolUtil.despawn(self)

func destroy() -> void:
	emit_drop(position, false)
	super.destroy()
