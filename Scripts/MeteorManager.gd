extends Node
## Meteor spawner / bookkeeping (008-shmup).
##
## W6 fixes two long-standing problems here:
##  * the base version instantiated a new rock on *every physics tick* until
##    the cap was reached and queue_free()d it on death -- now rocks come from
##    the meteor_* pools, so a full 50-rock field costs zero allocations;
##  * despawn_meteors() erased from `meteors` while iterating it (skipped
##    entries, occasional stale index) -- it now iterates a copy.
##
## max_meteors is authored per wave by WaveDirector and is capped at the
## baseline 50 by tools/w6_polish_test.gd.

#SCENES
@export var meteor_scene: PackedScene

#EXPORT
@export var max_meteor_distance_squared: int = 1500 * 1500
@export var min_meteor_distance: int = 900
@export var max_meteors: int = 50

#VARS
var meteors = []
var player

func _ready():
	player = get_parent().find_child("player")

func _physics_process(_delta):
	despawn_meteors()
	spawn_meteors()

func _get_spawn_position():
	if player != null:
		return player.position
	else:
		return get_window().size / 2

func despawn_meteors():
	# Reverse index loop: destroy() erases from `meteors` mid-iteration, and the
	# previous `for meteor in meteors.duplicate()` allocated a fresh Array every
	# single physics frame (up to 60 allocations/s in the steady state this pass
	# claims is allocation-free -- W6 review PERF F4 / CODE MEDIUM-3).
	for i in range(meteors.size() - 1, -1, -1):
		var meteor = meteors[i]
		if not is_instance_valid(meteor):
			meteors.remove_at(i)
			continue
		if meteor.position.distance_squared_to(_get_spawn_position()) > max_meteor_distance_squared:
			meteor.destroy()

func spawn_meteors():
	if meteors.size() >= max_meteors:
		return
	# Big rocks only, matching the baseline spawner: medium/small exist purely
	# as shatter fragments (Meteor.shatter_to_pieces). PoolManager sizes the
	# meteor_big pool to the largest authored wave cap so this request is served
	# by the pool instead of by PoolUtil's instantiate() fallback.
	var meteor := PoolUtil.spawn(self, "meteor_big", meteor_scene, get_parent())
	if meteor == null:
		return
	var distance = randi() % 100 + min_meteor_distance
	meteor.call("setup", _get_spawn_position(), self, distance)

func remove_meteor(meteor):
	meteors.erase(meteor)

## Deferred entry point for a big rock breaking up: the shatter happens inside
## a body_entered signal, and adding a physics body while the server flushes
## queries is rejected, so Meteor.gd hands the piece list here and it runs on
## the next idle frame (the manager is always in the tree, the rock is not).
func spawn_pooled_at(pieces: Array, at: Vector2) -> void:
	for piece in pieces:
		var meteor := PoolUtil.spawn(self, String(piece[0]), piece[1], get_parent())
		if meteor == null:
			continue
		meteor.call("setup", at, self)

func add_meteor(meteor):
	meteors.append(meteor)

#GROUP restartable
func restart():
	# Iterate a copy: destroy() erases from `meteors` mid-loop.
	for meteor in meteors.duplicate():
		meteor.destroy()
	meteors.clear()
