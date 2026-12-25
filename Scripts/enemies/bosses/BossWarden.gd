extends "res://Scripts/enemies/bosses/BossBase.gd"
class_name BossWarden
## boss_warden "Rim Warden" (Ch2) base HP 140, accent #9AD2FF.
## P1 spiral 2 arms, 4deg/shot, 3.5, 0.25s; P2 wall gap 110, spacing 24,
## 4.0 every 4.0s, gap drifts sine +/-120 (6s); P3 spiral 3 arms + aimed
## burst 2/0.2/5.0 every 3.0s.

func _init() -> void:
	boss_id = "boss_warden"
	base_hp = 140
	accent_color = Color(0x9A / 255.0, 0xD2 / 255.0, 1.0)
	drift_amp = 30.0
	drift_period = 6.0
	points = 700

func phase_defs() -> Array:
	return [
		{"pattern": "spiral", "arms": 2, "step": 4.0, "speed": 3.5, "interval": 0.25},
		{"pattern": "wall_with_gap", "gap": 110.0, "spacing": 24.0, "speed": 4.0,
			"interval": 4.0, "gap_drift": 120.0, "gap_period": 6.0},
		{"pattern": "spiral", "arms": 3, "step": 4.0, "speed": 3.5, "interval": 0.25,
			"secondary": {"pattern": "aimed_burst", "count": 2, "interval": 0.2, "speed": 5.0, "interval_fire": 3.0}},
	]
