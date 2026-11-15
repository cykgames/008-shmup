extends RigidBody2D

const Bullet = preload("res://Scripts/Bullet.gd")
const Player = preload("res://Scripts/Player.gd")

@export var explosion: PackedScene
@export var info_text: PackedScene

@export var speed: float

var player

func _ready():
	player = get_parent().find_child("player")
	contact_monitor = true
	max_contacts_reported = 10
	add_to_group("aim_targets")
	add_to_group("enemies")

func setup(pos, dist = 1000):
	position = pos
	rotation_degrees = randi() % 360
	move_local_y(-dist)

func _physics_process(_delta):
	# Face the player (sprite faces -Y). Guarded: look_at() errors when the
	# target coincides with our position, so compute the angle directly.
	if player != null and is_instance_valid(player):
		var d: Vector2 = player.position - position
		if d.length_squared() > 1.0:
			rotation = d.angle() + PI / 2.0
	move_local_y(-speed)

func _on_enemy_body_entered(body):
	if body is Bullet:
		player.add_score(10)
		_create_info("+ 10P", Color(0,1,0))
		destroy()
	if body is Player:
		player.add_health(-10)
		destroy()

func _create_info(info, color):
	var new_info_text = info_text.instantiate()
	new_info_text.setup(info, position, color)
	get_parent().add_child(new_info_text)

func destroy():
	var new_explosion = explosion.instantiate()
	new_explosion.setup(position)
	get_parent().add_child(new_explosion)
	queue_free()