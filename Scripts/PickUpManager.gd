extends Node
## Pickup spawner (008-shmup). W6: the two pickup kinds now come from the
## pickup_health / pickup_energy pools instead of instantiating a StaticBody2D
## every 4 s (which also never freed itself under headless audio -- see
## PickUp.gd).

var pickups = []
var player

func _ready():
	#init array of pickups like this, since exporting arrays of PackedScenes is bugged right now..
	pickups = [
		{"key": "pickup_health", "scene": load("res://Scenes/pickups/health_pickup.tscn")},
		{"key": "pickup_energy", "scene": load("res://Scenes/pickups/energy_pickup.tscn")},
	]
	# Relative lookup (base used absolute /root/main/player, which breaks
	# whenever main is nested, e.g. under the headless smoke driver).
	player = get_parent().find_child("player")

func _on_pickup_timer_timeout():
	if player == null:
		return
	# Base had `randi() % pickups.size() - 1` (precedence bug -> index -1).
	var spec: Dictionary = pickups[randi() % pickups.size()]
	var size = get_viewport().size
	var x = (randi() % int(size.x)) - (int(size.x / 2)) + player.position.x
	var y = (randi() % int(size.y)) - (int(size.y / 2)) + player.position.y
	var random_pickup := PoolUtil.spawn(self, String(spec["key"]), spec["scene"], get_parent())
	if random_pickup == null:
		return
	random_pickup.call("setup", Vector2(x, y))
