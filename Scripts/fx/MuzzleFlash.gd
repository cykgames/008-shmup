extends Node2D
## Pooled muzzle flash: one short barrel burst plus a hot core quad that is
## faded and grown over `lifetime`. Lives in the muzzle_flash pool, so a full
## autofire run costs zero allocations and the FX particle budget is the only
## thing that can suppress it.

@export var lifetime := 0.14

var _t := 0.0

func setup(pos: Vector2, rot: float) -> void:
	position = pos
	rotation = rot
	_t = 0.0
	$flash_particles.emitting = false
	$flash_particles.restart()
	$flash_particles.emitting = true
	$flash_quad.modulate = Color(1.0, 0.86, 0.55, 0.95)
	$flash_quad.scale = Vector2(0.18, 0.30)

func _physics_process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / lifetime, 0.0, 1.0)
	$flash_quad.modulate.a = 0.95 * (1.0 - k)
	$flash_quad.scale = Vector2(0.18 + 0.10 * k, 0.30 + 0.34 * k)
	if k >= 1.0:
		PoolUtil.despawn(self)
