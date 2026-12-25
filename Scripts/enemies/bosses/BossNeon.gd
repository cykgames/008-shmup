extends "res://Scripts/enemies/bosses/BossBase.gd"
class_name BossNeon
## boss_neon "Neon Overlord" (Ch9) base HP 420, accent #FF2E88.
## P1 aimed_burst 5/0.1/7.0 every 2.0s; P2 spiral 6 arms, 3deg, 5.5,
## 0.15s; P3 wall gap 96, 5.5 every 3.0s + fan 9/80deg/5.5 every 2.0s +
## summon 2 stealth every 10s (max 2 live).

func _init() -> void:
	boss_id = "boss_neon"
	base_hp = 420
	accent_color = Color(1.0, 0x2E / 255.0, 0x88 / 255.0)
	drift_amp = 55.0
	drift_period = 3.5
	points = 2100

func phase_defs() -> Array:
	return [
		{"pattern": "aimed_burst", "count": 5, "interval": 0.1, "speed": 7.0, "interval_fire": 2.0},
		{"pattern": "spiral", "arms": 6, "step": 3.0, "speed": 5.5, "interval": 0.15},
		{"pattern": "wall_with_gap", "gap": 96.0, "spacing": 24.0, "speed": 5.5, "interval": 3.0,
			"secondary": {"pattern": "fan", "count": 9, "spread": 80.0, "speed": 5.5, "interval": 2.0},
			"tertiary": {"pattern": "summon", "enemy": "stealth", "count": 2, "max_live": 2, "interval": 10.0}},
	]
