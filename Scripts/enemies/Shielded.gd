extends "res://Scripts/Enemy.gd"
class_name ShieldedEnemy
## shielded (enemies.md 1.10): HP 4, 60 pts, descent 2.5 with weave amp 50,
## period 3.0 s. Front 120 deg arc (shield faces the player) blocks bullet
## hits: a bullet travelling head-on into the shield (angle between bullet
## travel direction and facing >= 120 deg) deals 0 damage + ricochet spark;
## side/rear hits deal full damage. Elite drop table.


func _ready() -> void:
	super._ready()
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.texture = EnemyArt.make_texture("shielded", EnemyArt.active_skin)

func setup(pos, dist = 1000) -> void:

	_drop_emitted = false
	position = pos
	rotation = PI
	_hp_left = maxi(1, hp)
	_age = 0.0

func _physics_process(delta: float) -> void:
	_age += delta
	if EnemyCommon.despawn_if_far(self, player, despawn_distance):
		return
	position.y += 2.5
	position.x += sin(_age * TAU / 3.0) * 50.0 * delta
	if player != null and is_instance_valid(player):
		var d: Vector2 = (player as Node2D).position - position
		if d.length_squared() > 1.0:
			rotation = d.angle() + PI / 2.0
	if EnemyCommon.off_screen(position, self, 40.0):
		PoolUtil.despawn(self)

func _on_enemy_body_entered(body: Node) -> void:
	if not PoolUtil.is_live(self):
		return
	if body is Bullet:
		var bullet_dir := (body as Node2D).rotation - PI / 2.0
		var facing := rotation - PI / 2.0
		if absf(wrapf(bullet_dir - facing, -PI, PI)) >= deg_to_rad(120.0):
			_spawn_spark()
			var sprite := get_node_or_null("sprite")
			if sprite != null:
				sprite.modulate = Color(0.7, 0.9, 1.0)
			return
		_hp_left -= 1
		if _hp_left > 0:
			_spawn_spark()
			return
		var live_player := player if (player != null and is_instance_valid(player)) else null
		if live_player != null:
			live_player.add_score(points)
		_create_info("+ " + str(points) + "P", Color(0, 1, 0))
		PoolUtil.shake(self, 5.0)
		destroy()
	elif body is Player:
		if player != null and is_instance_valid(player):
			player.add_health(-10)
		destroy()

func destroy() -> void:
	emit_drop(position, true)
	super.destroy()
