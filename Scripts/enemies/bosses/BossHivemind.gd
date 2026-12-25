extends "res://Scripts/enemies/bosses/BossBase.gd"
class_name BossHivemind
## boss_hivemind "Solar Hive Mind" (Ch10) base HP 500, accent #FFD869.
## 4 phases (thresholds 0.70/0.35/0.15). P1 fan 13/120deg/5.5 every 2.0s;
## P2 spiral 5 arms, 4deg, 5.5, 0.18s + summon 3 kamikaze every 7s (max 5);
## P3 wall gap 96, 5.5 every 3.5s + laser_sweep 70deg over 3.0s (beam 26);
## P4 enrage (<15%): all patterns at +20% bullet speed (cap 9.0).

func _init() -> void:
	boss_id = "boss_hivemind"
	base_hp = 500
	accent_color = Color(1.0, 0xD8 / 255.0, 0x69 / 255.0)
	drift_amp = 40.0
	drift_period = 4.0
	phase_thresholds = [0.70, 0.35, 0.15]
	points = 2500

func phase_defs() -> Array:
	return [
		{"pattern": "fan", "count": 13, "spread": 120.0, "speed": 5.5, "interval": 2.0},
		{"pattern": "spiral", "arms": 5, "step": 4.0, "speed": 5.5, "interval": 0.18,
			"secondary": {"pattern": "summon", "enemy": "kamikaze", "count": 3, "max_live": 5, "interval": 7.0}},
		{"pattern": "wall_with_gap", "gap": 96.0, "spacing": 24.0, "speed": 5.5, "interval": 3.5,
			"secondary": {"pattern": "laser_sweep", "sweep": 70.0, "duration": 3.0, "beam_width": 26.0, "interval": 3.5}},
		{"pattern": "fan", "count": 13, "spread": 120.0, "speed": 5.5, "interval": 2.0,
			"secondary": {"pattern": "spiral", "arms": 5, "step": 4.0, "speed": 5.5, "interval": 0.18}},
	]
