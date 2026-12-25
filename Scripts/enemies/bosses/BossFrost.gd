extends "res://Scripts/enemies/bosses/BossBase.gd"
class_name BossFrost
## boss_frost "Frost Monarch" (Ch6) base HP 300, accent #CFF4FF.
## P1 fan 7/70deg/5.0 every 2.0s, mirror offset +/-10deg alternating;
## P2 wall gap 96, 4.5 every 3.5s + summon 2 simple (icicle) every 8s;
## P3 laser_sweep 60deg over 3.0s (beam 20) + spiral 3 arms, 5.5, 0.25s.

func _init() -> void:
	boss_id = "boss_frost"
	base_hp = 300
	accent_color = Color(0xCF / 255.0, 0xF4 / 255.0, 1.0)
	drift_amp = 45.0
	drift_period = 4.0
	points = 1500

func phase_defs() -> Array:
	return [
		{"pattern": "fan", "count": 7, "spread": 70.0, "speed": 5.0, "interval": 2.0, "mirror_offset": 10.0},
		{"pattern": "wall_with_gap", "gap": 96.0, "spacing": 24.0, "speed": 4.5, "interval": 3.5,
			"secondary": {"pattern": "summon", "enemy": "simple", "count": 2, "max_live": 6, "interval": 8.0}},
		{"pattern": "laser_sweep", "sweep": 60.0, "duration": 3.0, "beam_width": 20.0, "interval": 4.5,
			"secondary": {"pattern": "spiral", "arms": 3, "step": 4.0, "speed": 5.5, "interval": 0.25}},
	]
