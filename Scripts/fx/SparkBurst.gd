extends Node2D
## Pooled impact spark: a short radial burst used for "hit but not destroyed"
## feedback (armoured tank enemies) and for meteor chipping. Cheapest FX in
## the budget table, so it is the first one the budget drops.

@export var lifetime := 0.34

var _t := 0.0

func setup(pos: Vector2) -> void:
	position = pos
	_t = 0.0
	$spark_particles.emitting = false
	$spark_particles.restart()
	$spark_particles.emitting = true

func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= lifetime:
		PoolUtil.despawn(self)
