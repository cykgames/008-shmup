extends "res://Scripts/enemies/bosses/BossBase.gd"
class_name BossLeviathan
## boss_leviathan "Abyss Leviathan" (Ch8) base HP 380, accent #7FFFE8.
## P1 fan 5/40deg/5.0 every 1.5s (sine swim, amp 180, 5s); P2 aimed_burst
## 3/0.15/6.0 every 2.2s + summon 6 simple (bubbles) every 5s; P3 wall gap
## 100, 5.0 every 4.0s + laser_sweep 45deg over 2.2s (beam 22).

func _init() -> void:
	boss_id = "boss_leviathan"
	base_hp = 380
	accent_color = Color(0x7F / 255.0, 1.0, 0xE8 / 255.0)
	drift_amp = 180.0
	drift_period = 5.0
	points = 1900

func phase_defs() -> Array:
	return [
		{"pattern": "fan", "count": 5, "spread": 40.0, "speed": 5.0, "interval": 1.5},
		{"pattern": "aimed_burst", "count": 3, "interval": 0.15, "speed": 6.0, "interval_fire": 2.2,
			"secondary": {"pattern": "summon", "enemy": "simple", "count": 6, "max_live": 8, "interval": 5.0}},
		{"pattern": "wall_with_gap", "gap": 100.0, "spacing": 24.0, "speed": 5.0, "interval": 4.0,
			"secondary": {"pattern": "laser_sweep", "sweep": 45.0, "duration": 2.2, "beam_width": 22.0, "interval": 4.0}},
	]
