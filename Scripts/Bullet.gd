extends RigidBody2D
## Player bullet (008-shmup).
##
## The base version tore its own sprite / light / collision children out with
## queue_free() on the first hit and then waited for a 10 s timer to free the
## body -- unpoolable and leaky. Now the whole bullet is released back to the
## bullet pool on hit or on timeout, and the pool restores the children.

const PickUp = preload("res://Scripts/pickups/PickUp.gd")

#EXPORTS
@export var speed: float = 10.0

# contact_monitor / max_contacts_reported are authored in player_bullet.tscn --
# setting them per acquire would hit the physics server during a flush.

func setup(pos, rot = 0, dist = 0):
	position = pos
	rotation = rot
	$timer.stop()
	$timer.start()
	move_local_y(-dist)

func _physics_process(_delta):
	move_local_y(-speed)

func _on_timer_timeout():
	PoolUtil.despawn(self)

func _on_player_bullet_body_shape_entered(_body_id, body, _body_shape, _local_shape):
	if not PoolUtil.is_live(self):
		return
	if body is PickUp:
		return
	PoolUtil.despawn(self)
