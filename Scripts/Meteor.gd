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

## Group membership only. Velocity is NOT set here: _ready() is a first-tree-entry
## hook, and ObjectPool now re-fires it via request_ready() on every re-acquire,
## but the authoritative per-spawn state belongs in setup() (see below).
func _ready():
	add_to_group("aim_targets")

## Groups survive remove_child, so a pooled rock must leave aim_targets when
## it is detached -- Player auto-aims over this group every physics frame.
func _exit_tree():
	remove_from_group("aim_targets")

## Full per-spawn reset. W6 review DIFFICULTY HIGH-1: the random velocity used
## to live in _ready(), which Godot 4 does not re-run on pool re-entry, while
## ObjectPool._activate() zeroes the body -- so every recycled rock was parked
## at 0 px/s and the field became a motionless minefield that followed the
## player (scripted pilot: 1 death / 4 runs, score 1/4 of baseline). Velocity
## randomisation therefore lives here, on the re-acquire path.
func setup(pos, meteor_mgr, dist = 0):
	self.meteor_manager = meteor_mgr
	self.meteor_manager.add_meteor(self)
	position = pos
	rotation_degrees = randi() % 360
	move_local_y(-dist)
	# Velocity is assigned directly rather than with apply_impulse(): the pool
	# un-freezes bodies with set_deferred (physics flush), so an impulse issued
	# here would hit a still-frozen body and be discarded. The /mass keeps the
	# baseline speed envelope (impulse/mass: big 300, medium 600, small 1200
	# px/s per axis) that the W6 direct assignment had silently halved/quartered.
	var m := maxf(mass, 0.05)
	linear_velocity = Vector2(randf_range(-10, 10), randf_range(-10, 10)) * 30.0 / m
	angular_velocity = randf_range(-1.5, 1.5)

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
