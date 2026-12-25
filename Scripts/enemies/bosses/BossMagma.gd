extends "res://Scripts/enemies/bosses/BossBase.gd"
class_name BossMagma
## boss_magma "Magma Forge" (Ch7) base HP 340, accent #FF6A1E.
## P1 fan 9/90deg/5.0 every 2.0s; P2 aimed_burst 5/0.12/6.5 every 2.5s +
## mines every 4s (summoned as mine enemies, drift 1.5); P3 wall gap 96,
## 5.0 every 4.0s + spiral 4 arms, 5.0, 0.2s.

func _init() -> void:
	boss_id = "boss_magma"
	base_hp = 340
	accent_color = Color(1.0, 0x6A / 255.0, 0x1E / 255.0)
	drift_amp = 35.0
	drift_period = 4.0
	points = 1700

func phase_defs() -> Array:
	return [
		{"pattern": "fan", "count": 9, "spread": 90.0, "speed": 5.0, "interval": 2.0},
		{"pattern": "aimed_burst", "count": 5, "interval": 0.12, "speed": 6.5, "interval_fire": 2.5,
			"secondary": {"pattern": "summon", "enemy": "mine", "count": 3, "max_live": 6, "interval": 4.0}},
		{"pattern": "wall_with_gap", "gap": 96.0, "spacing": 24.0, "speed": 5.0, "interval": 4.0,
			"secondary": {"pattern": "spiral", "arms": 4, "step": 4.0, "speed": 5.0, "interval": 0.2}},
	]
