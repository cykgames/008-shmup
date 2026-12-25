extends "res://Scripts/Enemy.gd"
class_name SplitterEnemy
## splitter (enemies.md 1.8): HP 3, 20 pts. Straight descent 2.5 px/tick
## with sine amp 30, period 2.0 s. On death spawns 2 shards at pos +/- 30 px
## perpendicular to travel, shard velocity = parent heading rotated +/-60
## deg at speed 3.5. Shards are spawned synchronously before despawn so the
## pool fallback host is still valid (deferred spawn after despawn would
## lose the parent reference).


const SHARD_SCENE: PackedScene = preload("res://Scenes/enemies/splitter_shard.tscn")

func _ready() -> void:
	super._ready()
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.texture = EnemyArt.make_texture("splitter", EnemyArt.active_skin)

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
	position.x += sin(_age * TAU / 2.0) * 30.0 * delta
	if EnemyCommon.off_screen(position, self, 40.0):
		PoolUtil.despawn(self)

func destroy() -> void:
	emit_drop(position, false)
	var heading := Vector2.DOWN.rotated(rotation - PI / 2.0)
	var perp := Vector2(-heading.y, heading.x)
	for sign in [-1.0, 1.0]:
		var shard := PoolUtil.spawn(self, "enemy_splitter_shard", SHARD_SCENE)
		if shard != null:
			var vel := heading.rotated(deg_to_rad(60.0 * sign)) * 3.5
			shard.call("setup", position + perp * 30.0 * sign, 1000, vel)
	super.destroy()
