class_name WeaponDefs
extends RefCounted
## Weapon definitions: 6 weapons x 5 power levels.
## Every number is taken verbatim from docs/design/weapons_pickups.md
## section 1.3 (per-weapon tables) and section 1.4 (DPS balance table).
## Speeds are px/s; WeaponSystem converts to px/tick (speed / 60).
## power_table entries carry the full shot spec:
##   shots, damage, interval, speed, spread_deg, lateral_offsets,
##   pierce, turn_dps, max_speed, accel, aoe_radius, aoe_damage,
##   range_px, energy_cost (per volley, per power).

const WEAPONS := {
	"vulcan": {
		"name": "Vulcan",
		"desc": "Fast forward stream, reliable single-target.",
		"color": Color(1.0, 0.82, 0.29), # #FFD24A
		"fire_interval": 0.100,
		"energy_cost": [2, 3, 3, 4, 5],
		"power_table": [
			{"shots": 1, "damage": 7, "interval": 0.100, "speed": 900.0, "spread_deg": 0.0, "lateral_offsets": [0.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 900.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 2},
			{"shots": 2, "damage": 5, "interval": 0.100, "speed": 900.0, "spread_deg": 0.0, "lateral_offsets": [-5.0, 5.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 900.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 3},
			{"shots": 3, "damage": 5, "interval": 0.110, "speed": 900.0, "spread_deg": 0.0, "lateral_offsets": [0.0, -9.0, 9.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 900.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 3},
			{"shots": 4, "damage": 5, "interval": 0.120, "speed": 950.0, "spread_deg": 0.0, "lateral_offsets": [-13.0, -5.0, 5.0, 13.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 950.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 4},
			{"shots": 5, "damage": 5, "interval": 0.125, "speed": 950.0, "spread_deg": 0.0, "lateral_offsets": [0.0, -9.0, 9.0, -18.0, 18.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 950.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 5},
		],
	},
	"spread": {
		"name": "Spread",
		"desc": "Wide fan, close-range coverage.",
		"color": Color(0.498, 0.831, 1.0), # #7FD4FF
		"fire_interval": 0.160,
		"energy_cost": [3, 4, 5, 6, 7],
		"power_table": [
			{"shots": 3, "damage": 4, "interval": 0.160, "speed": 780.0, "spread_deg": 16.0, "lateral_offsets": [0.0, 0.0, 0.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 780.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 3},
			{"shots": 5, "damage": 3, "interval": 0.150, "speed": 780.0, "spread_deg": 28.0, "lateral_offsets": [0.0, 0.0, 0.0, 0.0, 0.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 780.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 4},
			{"shots": 7, "damage": 3, "interval": 0.155, "speed": 780.0, "spread_deg": 36.0, "lateral_offsets": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 780.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 5},
			{"shots": 9, "damage": 3, "interval": 0.160, "speed": 800.0, "spread_deg": 44.0, "lateral_offsets": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 800.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 6},
			{"shots": 11, "damage": 3, "interval": 0.165, "speed": 800.0, "spread_deg": 52.0, "lateral_offsets": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 800.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 7},
		],
	},
	"laser": {
		"name": "Laser",
		"desc": "Piercing beam, column pierce, energy-hungry.",
		"color": Color(0.702, 0.42, 1.0), # #B26BFF
		"fire_interval": 0.120,
		"energy_cost": [2, 3, 4, 5, 6],
		"power_table": [
			{"shots": 1, "damage": 8, "interval": 0.120, "speed": 1400.0, "spread_deg": 0.0, "lateral_offsets": [0.0], "pierce": 1, "turn_dps": 0.0, "max_speed": 1400.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 2},
			{"shots": 1, "damage": 12, "interval": 0.120, "speed": 1400.0, "spread_deg": 0.0, "lateral_offsets": [0.0], "pierce": 2, "turn_dps": 0.0, "max_speed": 1400.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 3},
			{"shots": 2, "damage": 8, "interval": 0.120, "speed": 1400.0, "spread_deg": 0.0, "lateral_offsets": [-6.0, 6.0], "pierce": 2, "turn_dps": 0.0, "max_speed": 1400.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 4},
			{"shots": 2, "damage": 10, "interval": 0.120, "speed": 1400.0, "spread_deg": 0.0, "lateral_offsets": [-6.0, 6.0], "pierce": 3, "turn_dps": 0.0, "max_speed": 1400.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 5},
			{"shots": 3, "damage": 8, "interval": 0.120, "speed": 1400.0, "spread_deg": 0.0, "lateral_offsets": [0.0, -10.0, 10.0], "pierce": 4, "turn_dps": 0.0, "max_speed": 1400.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 6},
		],
	},
	"homing": {
		"name": "Homing",
		"desc": "Seeking missiles, zero-aim convenience.",
		"color": Color(1.0, 0.541, 0.239), # #FF8A3D
		"fire_interval": 0.220,
		"energy_cost": [4, 5, 6, 7, 8],
		"power_table": [
			{"shots": 1, "damage": 14, "interval": 0.220, "speed": 520.0, "spread_deg": 0.0, "lateral_offsets": [0.0], "pierce": 0, "turn_dps": 200.0, "max_speed": 760.0, "accel": 240.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 4},
			{"shots": 2, "damage": 11, "interval": 0.220, "speed": 520.0, "spread_deg": 0.0, "lateral_offsets": [-8.0, 8.0], "pierce": 0, "turn_dps": 240.0, "max_speed": 760.0, "accel": 240.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 5},
			{"shots": 3, "damage": 10, "interval": 0.220, "speed": 520.0, "spread_deg": 0.0, "lateral_offsets": [-8.0, 0.0, 8.0], "pierce": 0, "turn_dps": 280.0, "max_speed": 760.0, "accel": 240.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 6},
			{"shots": 4, "damage": 9, "interval": 0.215, "speed": 540.0, "spread_deg": 0.0, "lateral_offsets": [-16.0, -8.0, 8.0, 16.0], "pierce": 0, "turn_dps": 320.0, "max_speed": 780.0, "accel": 240.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 7},
			{"shots": 6, "damage": 7, "interval": 0.210, "speed": 540.0, "spread_deg": 0.0, "lateral_offsets": [-24.0, -16.0, -8.0, 8.0, 16.0, 24.0], "pierce": 0, "turn_dps": 360.0, "max_speed": 780.0, "accel": 240.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 0.0, "energy_cost": 8},
		],
	},
	"plasma": {
		"name": "Plasma",
		"desc": "Slow AoE orbs, crowd control.",
		"color": Color(0.345, 1.0, 0.608), # #58FF9B
		"fire_interval": 0.340,
		"energy_cost": [5, 6, 7, 8, 9],
		"power_table": [
			{"shots": 1, "damage": 22, "interval": 0.340, "speed": 380.0, "spread_deg": 0.0, "lateral_offsets": [0.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 380.0, "accel": 0.0, "aoe_radius": 48.0, "aoe_damage": 11, "range_px": 0.0, "energy_cost": 5},
			{"shots": 2, "damage": 17, "interval": 0.340, "speed": 380.0, "spread_deg": 0.0, "lateral_offsets": [-8.0, 8.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 380.0, "accel": 0.0, "aoe_radius": 54.0, "aoe_damage": 8, "range_px": 0.0, "energy_cost": 6},
			{"shots": 3, "damage": 15, "interval": 0.335, "speed": 380.0, "spread_deg": 0.0, "lateral_offsets": [-8.0, 0.0, 8.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 380.0, "accel": 0.0, "aoe_radius": 60.0, "aoe_damage": 7, "range_px": 0.0, "energy_cost": 7},
			{"shots": 3, "damage": 19, "interval": 0.340, "speed": 400.0, "spread_deg": 0.0, "lateral_offsets": [-8.0, 0.0, 8.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 400.0, "accel": 0.0, "aoe_radius": 66.0, "aoe_damage": 9, "range_px": 0.0, "energy_cost": 8},
			{"shots": 4, "damage": 17, "interval": 0.340, "speed": 400.0, "spread_deg": 0.0, "lateral_offsets": [-16.0, -8.0, 8.0, 16.0], "pierce": 0, "turn_dps": 0.0, "max_speed": 400.0, "accel": 0.0, "aoe_radius": 72.0, "aoe_damage": 8, "range_px": 0.0, "energy_cost": 9},
		],
	},
	"wave": {
		"name": "Wave",
		"desc": "Close flame, infinite pierce, short range.",
		"color": Color(1.0, 0.361, 0.361), # #FF5C5C
		"fire_interval": 0.090,
		"energy_cost": [2, 3, 4, 5, 6],
		"power_table": [
			{"shots": 1, "damage": 6, "interval": 0.090, "speed": 700.0, "spread_deg": 0.0, "lateral_offsets": [0.0], "pierce": 99, "turn_dps": 0.0, "max_speed": 700.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 180.0, "energy_cost": 2},
			{"shots": 2, "damage": 5, "interval": 0.100, "speed": 700.0, "spread_deg": 0.0, "lateral_offsets": [-8.0, 8.0], "pierce": 99, "turn_dps": 0.0, "max_speed": 700.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 200.0, "energy_cost": 3},
			{"shots": 3, "damage": 5, "interval": 0.110, "speed": 700.0, "spread_deg": 0.0, "lateral_offsets": [-8.0, 0.0, 8.0], "pierce": 99, "turn_dps": 0.0, "max_speed": 700.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 220.0, "energy_cost": 4},
			{"shots": 4, "damage": 5, "interval": 0.120, "speed": 700.0, "spread_deg": 0.0, "lateral_offsets": [-16.0, -8.0, 8.0, 16.0], "pierce": 99, "turn_dps": 0.0, "max_speed": 700.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 240.0, "energy_cost": 5},
			{"shots": 5, "damage": 5, "interval": 0.125, "speed": 700.0, "spread_deg": 0.0, "lateral_offsets": [0.0, -8.0, 8.0, -16.0, 16.0], "pierce": 99, "turn_dps": 0.0, "max_speed": 700.0, "accel": 0.0, "aoe_radius": 0.0, "aoe_damage": 0, "range_px": 260.0, "energy_cost": 6},
		],
	},
}

static func weapon_ids() -> Array:
	return WEAPONS.keys()

static func def(id: String) -> Dictionary:
	if not WEAPONS.has(id):
		return {}
	return WEAPONS[id]

## Shot spec for (id, power 1..5). Returns {} for unknown id / bad power.
## The returned dict is a copy; callers may mutate it safely.
static func power_spec(id: String, power: int) -> Dictionary:
	if not WEAPONS.has(id):
		return {}
	var table: Array = WEAPONS[id]["power_table"]
	if power < 1 or power > table.size():
		return {}
	var spec: Dictionary = table[power - 1].duplicate()
	spec["weapon_id"] = id
	return spec

## Direct-damage DPS per weapon per power: shots * damage / interval.
## Plasma uses direct damage only (AoE excluded), matching section 1.4.
static func dps_table() -> Dictionary:
	var out := {}
	for id in WEAPONS.keys():
		var row: Array = []
		for p in range(1, 6):
			var spec := power_spec(id, p)
			row.append(float(spec["shots"]) * float(spec["damage"]) / float(spec["interval"]))
		out[id] = row
	return out
