extends "res://Scripts/Enemy.gd"
class_name MineEnemy
## Bomber mine (enemies.md 1.9): HP 1, 5 pts. Drifts 1.2 px/tick down with
## x += sin(age*TAU/1.6)*0.5. Detonates (AoE 30 px, 5 dmg) when the player
## comes within 40 px or when shot. Despawns below the screen.


func _ready() -> void:
	super._ready()
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.texture = EnemyArt.make_texture("mine", EnemyArt.active_skin)

func setup(pos, dist = 1000) -> void:

	_drop_emitted = false
	position = pos
	rotation = PI
	_hp_left = maxi(1, hp)
	_age = 0.0

func _physics_process(delta: float) -> void:
	_age += delta
	position.y += 1.2
	position.x += sin(_age * TAU / 1.6) * 0.5
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.modulate = Color(2.0, 0.6, 0.6) if int(_age * 2.0) % 2 == 0 else Color.WHITE
	if player != null and is_instance_valid(player):
		if position.distance_to(player.position) <= 40.0:
			_detonate()
			return
	if position.y > EnemyCommon.viewport_size(self).y + 40.0:
		PoolUtil.despawn(self)

func _detonate() -> void:
	if player != null and is_instance_valid(player) and position.distance_to(player.position) <= 30.0:
		player.add_health(-5)
	emit_drop(position, false)
	super.destroy()

func _on_enemy_body_entered(body: Node) -> void:
	if not PoolUtil.is_live(self):
		return
	if body is Bullet:
		_detonate()
	elif body is Player:
		_detonate()

func destroy() -> void:
	super.destroy()
