extends Node2D
## Floating score/damage text (008-shmup). Pooled: the AnimationPlayer autoplay
## replays on every tree re-entry, so setup() only has to place and tint it.

func setup(text, position_new, color):
	$label.text = text
	modulate = color
	position = position_new

func _on_anim_player_animation_finished(_anim_name):
	PoolUtil.despawn(self)
