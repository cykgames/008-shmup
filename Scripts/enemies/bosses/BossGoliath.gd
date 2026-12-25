extends "res://Scripts/enemies/bosses/BossBase.gd"
class_name BossGoliath
## boss_goliath "Dust Goliath" (Ch3) base HP 180, accent #FF8A3C.
## P1 fan 9/80deg/4.0 every 2.5s; P2 wall gap 96, 4.0 every 3.5s + summon
## 3 weaver every 10s; P3 laser_sweep 50deg over 2.5s + fan 5/40deg/4.5
## every 2.0s between sweeps.

func _init() -> void:
	boss_id = "boss_goliath"
	base_hp = 180
	accent_color = Color(1.0, 0x8A / 255.0, 0x3C / 255.0)
	drift_amp = 20.0
	drift_period = 5.0
	hover_y = 160.0
	points = 900

func phase_defs() -> Array:
	return [
		{"pattern": "fan", "count": 9, "spread": 80.0, "speed": 4.0, "interval": 2.5},
		{"pattern": "wall_with_gap", "gap": 96.0, "spacing": 24.0, "speed": 4.0, "interval": 3.5,
			"secondary": {"pattern": "summon", "enemy": "weaver", "count": 3, "max_live": 6, "interval": 10.0}},
		{"pattern": "laser_sweep", "sweep": 50.0, "duration": 2.5, "beam_width": 24.0, "interval": 4.5,
			"secondary": {"pattern": "fan", "count": 5, "spread": 40.0, "speed": 4.5, "interval": 2.0}},
	]
