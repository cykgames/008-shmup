extends Node2D
## Explosion FX (008-shmup). Pooled: setup() re-arms the one-shot burst instead
## of the base behaviour of instantiating a fresh 500-particle node per kill.
## Despawn is driven by a life timer rather than the audio `finished` signal,
## which never fires under the headless/dummy audio driver.

## Real burst length is particle lifetime 1.2 / speed_scale 2.25 = 0.533 s, so
## the previous 0.8 s held every pool slot (and its 96-particle budget claim)
## ~50 % longer than the explosion was on screen -- the binding constraint on
## the 6-slot explosion pool (W6 review VISUAL F-11).
@export var lifetime := 0.56

var _t := 0.0
var _done := false

func setup(pos, emitting = true):
	position = pos
	_done = false
	_t = 0.0
	# VFX: one-shot additive flash halo (pooled child, zero runtime allocs).
	$flash.visible = emitting
	$flash.scale = Vector2(0.45, 0.45)
	$flash.modulate.a = 0.9
	$explosion_particles.emitting = false
	$explosion_particles.restart()
	$explosion_particles.emitting = emitting
	$explosion_sound.stop()
	$explosion_sound.play()

func _physics_process(delta):
	if _done:
		return
	_t += delta
	if $flash.visible:
		var k := clampf(_t / lifetime, 0.0, 1.0)
		var s := 0.45 + 1.55 * k
		$flash.scale = Vector2(s, s)
		$flash.modulate.a = 0.9 * (1.0 - k) * (1.0 - k)
	if _t >= lifetime:
		_retire()

func _on_explosion_sound_finished():
	_retire()

func _retire():
	if _done:
		return
	_done = true
	$flash.visible = false
	$explosion_particles.emitting = false
	# Stop the jingle on the way out: the pool detaches this node immediately,
	# and an AudioStreamPlayer2D left playing keeps its bus voice (and its
	# AudioStreamPlayback) alive -- 11 live players were measured at t=1800 with
	# only 6 explosion slots, i.e. one leaked playback per burst
	# (W6 review PERF F10).
	$explosion_sound.stop()
	PoolUtil.despawn(self)
