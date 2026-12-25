extends "res://Scripts/Enemy.gd"
class_name BomberEnemy
## bomber (enemies.md 1.9): HP 4, 50 pts, speed 1.5. Drops 1 mine every
## 2.0 s while on-screen, max 6 per bomber. Elite drop table.


const MINE_SCENE: PackedScene = preload("res://Scenes/enemies/mine.tscn")

var _drop_timer := 2.0
var _dropped := 0

func _ready() -> void:
	super._ready()
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.texture = EnemyArt.make_texture("bomber", EnemyArt.active_skin)

func setup(pos, dist = 1000) -> void:

	_drop_emitted = false
	position = pos
	rotation = PI
	_hp_left = maxi(1, hp)
	_age = 0.0
	_drop_timer = 2.0
	_dropped = 0

func _physics_process(delta: float) -> void:
	_age += delta
	if EnemyCommon.despawn_if_far(self, player, despawn_distance):
		return
	position.y += 1.5
	if _dropped < 6:
		_drop_timer -= delta
		if _drop_timer <= 0.0:
			_drop_timer = 2.0
			_dropped += 1
			var mine := PoolUtil.spawn(self, "enemy_mine", MINE_SCENE)
			if mine != null:
				mine.call("setup", position + Vector2(0.0, 24.0))
	if EnemyCommon.off_screen(position, self, 40.0):
		PoolUtil.despawn(self)

func destroy() -> void:
	emit_drop(position, true)
	super.destroy()
