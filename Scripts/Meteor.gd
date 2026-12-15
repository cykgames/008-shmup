extends RigidBody2D
## Meteor body (008-shmup). W6: recycling through PoolManager instead of
## instantiate/queue_free per rock, pooled explosion + score-popup FX, and a
## budgeted screen-shake request on the big rock break-up.

enum SIZE {BIG, MEDIUM, SMALL}

const Bullet = preload("res://Scripts/Bullet.gd")

#SCENES
@export var medium_meteor_scene: PackedScene
@export var small_meteor_scene: PackedScene
@export var explosion: PackedScene
@export var info_text: PackedScene

#EXPORT
@export var size: SIZE
@export var points: int

#VARS
var speed = Vector2(0, 0)
var meteor_manager = null
## Container the pool spawns siblings into. Captured while this rock is still
## in the tree: explode() releases the rock, after which get_parent() is null.
var _root: Node = null

func _ready():
	# Velocity is assigned directly rather than with apply_impulse(): the pool
	# un-freezes bodies with set_deferred (physics flush), so an impulse issued
	# here would hit a still-frozen body and be discarded.
	linear_velocity = Vector2(randf_range(-10, 10), randf_range(-10, 10)) * 30
	angular_velocity = randf_range(-1.5, 1.5)
	add_to_group("aim_targets")

## Groups survive remove_child, so a pooled rock must leave aim_targets when
## it is detached -- Player auto-aims over this group every physics frame.
func _exit_tree():
	remove_from_group("aim_targets")

func setup(pos, meteor_mgr, dist = 0):
	self.meteor_manager = meteor_mgr
	self.meteor_manager.add_meteor(self)
	_root = get_parent()
	position = pos
	rotation_degrees = randi() % 360
	move_local_y(-dist)

func _on_meteor_body_entered(body):
	if not PoolUtil.is_live(self):
		return
	if body is Bullet && size == SIZE.BIG:
		explode()
		shatter_to_pieces()

	elif body is Bullet:
		explode()

func _create_info(info, color):
	var new_info_text := PoolUtil.spawn_fx(self, "info_text", info_text)
	if new_info_text != null:
		new_info_text.call("setup", info, position, color)

func shatter_to_pieces():
	if meteor_manager == null or not is_instance_valid(meteor_manager):
		return
	var pieces: Array = [
		["meteor_medium", medium_meteor_scene],
		["meteor_medium", medium_meteor_scene],
		["meteor_small", small_meteor_scene],
	]
	# position is captured now; the rock itself is already released by explode().
	meteor_manager.call_deferred("spawn_pooled_at", pieces, position)

func destroy():
	if meteor_manager != null:
		meteor_manager.remove_meteor(self)
	PoolUtil.despawn(self)

func explode():
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		player.add_score(points)
	_create_info("+ " + str(points) + "P", Color(0, 1, 0))
	var new_explosion := PoolUtil.spawn_fx(self, "explosion", explosion)
	if new_explosion != null:
		new_explosion.call("setup", position)
	if size == SIZE.BIG:
		PoolUtil.shake(self, 8.0)
	destroy()
