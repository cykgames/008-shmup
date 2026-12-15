extends Node2D
## Floating score/damage text (008-shmup). Pooled.
##
## W6 review CODE HIGH-3: this script used to rely on the AnimationPlayer
## `autoplay` to replay the float-up, but autoplay fires on the *first* tree
## entry only, so a recycled popup never emitted animation_finished, never
## released itself, and leaked one pool slot per reuse -- the 24-slot pool
## saturated after ~27 s and every "+N P" / "-N HP" popup was silently dropped
## afterwards (measured 8 of 9 reused instances stuck). The animation is now
## started explicitly in setup(), which is the pool's re-acquire hook.

func setup(text, position_new, color):
	$label.text = text
	modulate = color
	position = position_new
	# stop() first: a popup released mid-flight is still "playing", and play()
	# on a playing identical animation would be a no-op that never finishes.
	$anim_player.stop()
	$anim_player.play("move_up")

func _on_anim_player_animation_finished(_anim_name):
	PoolUtil.despawn(self)
