extends StaticBody2D
## Pickup base (008-shmup). W6: recycled through the pickup pools. The base
## version relied on the AudioStreamPlayer `finished` signal to free itself,
## which never fires under the headless/dummy audio driver -- one leaked node
## per pickup in every smoke run. Recycling is now timer-driven, and the
## collect jingle is a short tail on the same timer.

## VFX: additive halo tint, overridden per pickup type in the child scenes.
@export var glow_color := Color(1, 0.9, 0.6, 0.5)

func setup(pos):
	position = pos
	visible = true
	$sprite.show()
	$glow.show()
	$glow.modulate = glow_color
	$AnimationPlayer.play("scale")
	$life_timer.stop()
	$life_timer.start()

func pickup(player):
	$sound.play()
	$sprite.hide()
	$glow.hide()
	pickup_specific(player)
	$life_timer.stop()
	$life_timer.start(0.6)

func pickup_specific(_player):
	pass

func _on_sound_finished():
	PoolUtil.despawn(self)

func _on_life_timer_timeout():
	PoolUtil.despawn(self)

# restartable group
func restart():
	PoolUtil.despawn(self)
