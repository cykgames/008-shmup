extends "res://Scripts/enemies/bosses/BossBase.gd"
class_name BossTyrant
## boss_tyrant "Court Tyrant" (Ch5) base HP 260, accent #FF4E6E.
## P1 fan 11/100deg/4.5 every 2.2s; P2 summon 2 tank + 2 weaver every 9s
## (max 6) + aimed_burst 3/0.15/5.5 every 2.5s; P3 spiral 5 arms, 4deg,
## 5.0, 0.2s + wall gap 96, 4.5 every 5.0s.

func _init() -> void:
	boss_id = "boss_tyrant"
	base_hp = 260
	accent_color = Color(1.0, 0x4E / 255.0, 0x6E / 255.0)
	drift_amp = 50.0
	drift_period = 4.5
	points = 1300

func phase_defs() -> Array:
	return [
		{"pattern": "fan", "count": 11, "spread": 100.0, "speed": 4.5, "interval": 2.2},
		{"pattern": "aimed_burst", "count": 3, "interval": 0.15, "speed": 5.5, "interval_fire": 2.5,
			"secondary": {"pattern": "summon", "enemy": "tank", "count": 2, "max_live": 6, "interval": 9.0}},
		{"pattern": "spiral", "arms": 5, "step": 4.0, "speed": 5.0, "interval": 0.2,
			"secondary": {"pattern": "wall_with_gap", "gap": 96.0, "spacing": 24.0, "speed": 4.5, "interval": 5.0}},
	]
