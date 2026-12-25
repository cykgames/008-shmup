extends "res://Scripts/enemies/bosses/BossBase.gd"
class_name BossTempest
## boss_tempest "Tempest Core" (Ch4) base HP 220, accent #7FB4E8.
## P1 aimed_burst 4/0.12/6.0 every 2.0s; P2 spiral 4 arms, 5deg, 4.5,
## 0.2s; P3 wall gap 100, 4.5 every 4.5s + laser_sweep 40deg over 2.0s.

func _init() -> void:
	boss_id = "boss_tempest"
	base_hp = 220
	accent_color = Color(0x7F / 255.0, 0xB4 / 255.0, 0xE8 / 255.0)
	drift_amp = 40.0
	drift_period = 3.0
	points = 1100

func phase_defs() -> Array:
	return [
		{"pattern": "aimed_burst", "count": 4, "interval": 0.12, "speed": 6.0, "interval_fire": 2.0},
		{"pattern": "spiral", "arms": 4, "step": 5.0, "speed": 4.5, "interval": 0.2},
		{"pattern": "wall_with_gap", "gap": 100.0, "spacing": 24.0, "speed": 4.5, "interval": 4.5,
			"secondary": {"pattern": "laser_sweep", "sweep": 40.0, "duration": 2.0, "beam_width": 24.0, "interval": 4.5}},
	]
