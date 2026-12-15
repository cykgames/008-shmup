extends Node2D
## Explosion FX (008-shmup). Pooled: setup() re-arms the one-shot burst instead
## of the base behaviour of instantiating a fresh 500-particle node per kill.
## Despawn is driven by a life timer rather than the audio `finished` signal,
## which never fires under the headless/dummy audio driver.

@export var lifetime := 0.8

var _t := 0.0
var _done := false

func setup(pos, emitting = true):
	position = pos
	_done = false
	_t = 0.0
	$explosion_particles.emitting = false
	$explosion_particles.restart()
	$explosion_particles.emitting = emitting
	$explosion_sound.stop()
	$explosion_sound.play()

func _physics_process(delta):
	if _done:
		return
	_t += delta
	if _t >= lifetime:
		_retire()

func _on_explosion_sound_finished():
	_retire()

func _retire():
	if _done:
		return
	_done = true
	$explosion_particles.emitting = false
	PoolUtil.despawn(self)
