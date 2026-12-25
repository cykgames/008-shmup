extends "res://Scripts/enemies/bosses/BossBase.gd"
class_name BossHornet
## boss_hornet "Hornet Queen" (Ch1) base HP 100, accent #F2C230.
## P1 fan 5/40deg/4.0 every 1.8s; P2 aimed_burst 3/0.15/5.5 every 2.2s;
## P3 fan 7/60deg/4.5 every 1.6s + summon 2 kamikaze every 8s (max 4).

func _init() -> void:
	boss_id = "boss_hornet"
	base_hp = 100
	accent_color = Color(0xF2 / 255.0, 0xC2 / 255.0, 0x30 / 255.0)
	drift_amp = 60.0
	drift_period = 4.0
	points = 500

func phase_defs() -> Array:
	return [
		{"pattern": "fan", "count": 5, "spread": 40.0, "speed": 4.0, "interval": 1.8},
		{"pattern": "aimed_burst", "count": 3, "interval": 0.15, "speed": 5.5, "interval_fire": 2.2},
		{"pattern": "fan", "count": 7, "spread": 60.0, "speed": 4.5, "interval": 1.6,
			"secondary": {"pattern": "summon", "enemy": "kamikaze", "count": 2, "max_live": 4, "interval": 8.0}},
	]
