extends RefCounted
class_name LevelDefs
## Pure, deterministic level data for the 500-level campaign.
##
## Implements docs/RAIDEN_REBUILD_CONTRACT.md (level_config schema) and
## docs/design/levels.md (formulas, chapters, waves, bosses, rewards).
## Enemy ids come from docs/design/enemies.md section 1 (dart -> diver,
## shielder -> shielded, sentinel -> turret per the LVL task mapping).
## Boss ids come from docs/design/enemies.md section 2.
##
## Determinism: every discrete choice uses a RandomNumberGenerator seeded
## from the level number only. Never global randi()/randf().
## Headless-safe: pure data, no rendering server access.

const MAX_LEVEL := 500
const CHAPTER_COUNT := 10
const LEVELS_PER_CHAPTER := 50

const CHAPTER_CODES := ["DP", "RR", "DT", "ES", "TS", "FR", "MF", "NS", "HD", "SC"]
const CHAPTER_NAMES := [
	"Dawn Patrol", "Rim Runners", "Dust Tempest", "Ember Storm",
	"Titan's Shadow", "Frost Rift", "Magma Foundry", "Neon Sprawl",
	"Hive Depths", "Solar Crucible",
]
const CHAPTER_HAZARDS := [
	"", "meteors", "debris", "fire_rain", "meteors",
	"ice_shards", "fire_rain", "debris", "mines", "meteors",
]
const BOSS_IDS := [
	"boss_hornet", "boss_warden", "boss_goliath", "boss_tempest",
	"boss_tyrant", "boss_frost", "boss_magma", "boss_leviathan",
	"boss_neon", "boss_hivemind",
]
const BOSS_TITLES := [
	"Hornet Queen", "Rim Warden", "Dust Goliath", "Tempest Core",
	"Court Tyrant", "Frost Monarch", "Magma Forge", "Abyss Leviathan",
	"Neon Overlord", "Solar Hive Mind",
]

## Authoritative enemy roster (docs/design/enemies.md section 1).
const ROSTER := [
	"simple", "weaver", "tank", "diver", "sniper", "kamikaze",
	"orbiter", "splitter", "bomber", "shielded", "turret",
	"carrier", "stealth", "lancer",
]
const PATTERNS := ["line", "vee", "column", "pincer", "swarm", "orbit"]
const ENTRIES := ["top", "left", "right", "bottom"]
const HAZARDS := ["", "meteors", "mines", "debris", "ice_shards", "fire_rain"]

## Weighted enemy mix per chapter (1-based index - 1). Weights are
## normalized at read time; only roster ids appear.
const CHAPTER_MIXES := [
	{"simple": 0.8, "weaver": 0.2},
	{"simple": 0.55, "weaver": 0.25, "diver": 0.1, "sniper": 0.05, "kamikaze": 0.05},
	{"simple": 0.4, "weaver": 0.25, "tank": 0.1, "diver": 0.1, "sniper": 0.05, "splitter": 0.05, "kamikaze": 0.05},
	{"simple": 0.3, "weaver": 0.2, "tank": 0.15, "diver": 0.1, "sniper": 0.08, "splitter": 0.07, "shielded": 0.05, "lancer": 0.05},
	{"simple": 0.25, "weaver": 0.2, "tank": 0.2, "diver": 0.1, "sniper": 0.08, "splitter": 0.07, "shielded": 0.05, "bomber": 0.05},
	{"simple": 0.2, "weaver": 0.18, "tank": 0.15, "diver": 0.1, "sniper": 0.08, "splitter": 0.07, "shielded": 0.07, "turret": 0.07, "stealth": 0.04, "orbiter": 0.04},
	{"simple": 0.18, "weaver": 0.15, "tank": 0.15, "diver": 0.1, "sniper": 0.08, "splitter": 0.06, "shielded": 0.06, "turret": 0.06, "stealth": 0.05, "orbiter": 0.05, "carrier": 0.04, "bomber": 0.02},
	{"simple": 0.15, "weaver": 0.14, "tank": 0.13, "diver": 0.1, "sniper": 0.08, "splitter": 0.07, "shielded": 0.07, "turret": 0.07, "stealth": 0.06, "orbiter": 0.06, "carrier": 0.04, "bomber": 0.03},
	{"simple": 0.13, "weaver": 0.13, "tank": 0.12, "diver": 0.1, "sniper": 0.08, "splitter": 0.07, "shielded": 0.07, "turret": 0.07, "stealth": 0.06, "orbiter": 0.06, "carrier": 0.05, "bomber": 0.06},
	{"simple": 0.12, "weaver": 0.12, "tank": 0.12, "diver": 0.1, "sniper": 0.08, "splitter": 0.07, "shielded": 0.07, "turret": 0.08, "stealth": 0.06, "orbiter": 0.06, "carrier": 0.05, "bomber": 0.07},
]

static func level_count() -> int:
	return MAX_LEVEL

static func chapter_count() -> int:
	return CHAPTER_COUNT

static func levels_per_chapter() -> int:
	return LEVELS_PER_CHAPTER

static func chapter_of(level: int) -> int:
	return clampi((clampi(level, 1, MAX_LEVEL) - 1) / LEVELS_PER_CHAPTER + 1, 1, CHAPTER_COUNT)

static func is_boss_level(level: int) -> bool:
	return level >= 1 and level <= MAX_LEVEL and level % 10 == 0

static func boss_id_for(level: int) -> String:
	if not is_boss_level(level):
		return ""
	return BOSS_IDS[chapter_of(level) - 1]

static func sector_code(level: int) -> String:
	var ch := chapter_of(level)
	var idx := (clampi(level, 1, MAX_LEVEL) - 1) % LEVELS_PER_CHAPTER + 1
	return "%s-%02d" % [CHAPTER_CODES[ch - 1], idx]

static func level_name(level: int) -> String:
	var ch := chapter_of(level)
	var idx := (clampi(level, 1, MAX_LEVEL) - 1) % LEVELS_PER_CHAPTER + 1
	var code := sector_code(level)
	if idx % 10 == 0:
		return "%s  %s" % [code, BOSS_TITLES[ch - 1]]
	return "%s  %s" % [code, CHAPTER_NAMES[ch - 1]]

static func difficulty_of(level: int) -> float:
	var t := float(clampi(level, 1, MAX_LEVEL) - 1) / 499.0
	return clampf(1.0 + 4.0 * pow(t, 0.85), 1.0, 5.0)

static func spawn_interval_of(level: int) -> float:
	var t := float(clampi(level, 1, MAX_LEVEL) - 1) / 499.0
	return clampf(2.0 - 1.0 * t, 1.0, 2.0)

static func meteor_cap_of(level: int) -> int:
	var ch := chapter_of(level)
	if ch == 1:
		return 0
	var u := float((clampi(level, 1, MAX_LEVEL) - 1) % LEVELS_PER_CHAPTER) / 49.0
	var base := 0.4
	var cap := 50.0 * (base + (1.0 - base) * u) * (0.5 + 0.5 * float(ch - 1) / 9.0)
	return clampi(int(round(cap)), 0, 50)

static func hp_mul_of(level: int) -> float:
	var t := float(clampi(level, 1, MAX_LEVEL) - 1) / 499.0
	return 1.0 + 2.0 * t

static func boss_hp_mul(level: int) -> float:
	var ch := chapter_of(level)
	var k := ((clampi(level, 1, MAX_LEVEL) - 1) % LEVELS_PER_CHAPTER) / 10
	var base := 100.0 + 60.0 * float(ch - 1)
	return base * (1.0 + 0.5 * float(k - 1))

static func boss_phases(level: int) -> int:
	var k := ((clampi(level, 1, MAX_LEVEL) - 1) % LEVELS_PER_CHAPTER) / 10
	return clampi(1 + k, 2, 4)

static func stars_for(_level: int, deaths: int, bombs_used: int) -> int:
	if deaths > 0:
		return 1
	if bombs_used > 0:
		return 2
	return 3

static func clear_bonus(level: int, deaths: int, bombs_used: int) -> Dictionary:
	var ch := chapter_of(level)
	var base := 500 + 100 * ch
	var no_death := 1000 if deaths == 0 else 0
	var no_bomb := 500 if bombs_used == 0 else 0
	var boss_mult := 2 if is_boss_level(level) else 1
	var total := int((base + no_death + no_bomb) * boss_mult)
	return {"total": total, "stars": stars_for(level, deaths, bombs_used)}

static func _unlocked_patterns(level: int) -> Array:
	if level >= 80:
		return PATTERNS.duplicate()
	if level >= 40:
		return ["line", "vee", "column", "pincer", "swarm"]
	if level >= 25:
		return ["line", "vee", "column", "pincer"]
	if level >= 10:
		return ["line", "vee", "column"]
	if level >= 5:
		return ["line", "vee"]
	return ["line"]

static func _pick_entry(pattern: String, level: int, rng: RandomNumberGenerator) -> String:
	match pattern:
		"line", "swarm", "orbit":
			return "top"
		"vee":
			if level >= 251 and rng.randi() % 5 == 0:
				return "bottom"
			return "top"
		"column":
			if level >= 101 and rng.randi() % 3 != 0:
				return "left" if rng.randi() % 2 == 0 else "right"
			return "top"
		"pincer":
			return "left"
	return "top"

static func _pick_enemy(chapter: int, rng: RandomNumberGenerator) -> String:
	var mix: Dictionary = CHAPTER_MIXES[clampi(chapter, 1, CHAPTER_COUNT) - 1]
	var total := 0.0
	for key in mix.keys():
		total += maxf(0.0, float(mix[key]))
	if total <= 0.0:
		return "simple"
	var roll := rng.randf() * total
	for key in mix.keys():
		roll -= maxf(0.0, float(mix[key]))
		if roll <= 0.0:
			return String(key)
	return "simple"

static func _build_waves(level: int, boss: bool) -> Array:
	var t := float(level - 1) / 499.0
	var count_rng := RandomNumberGenerator.new()
	count_rng.seed = level
	var jitter := 0.4 if count_rng.randi() % 2 == 1 else 0.0
	var n_waves: int
	if boss:
		n_waves = clampi(2 + int(floor(t * 1.0 + jitter)), 2, 3)
	else:
		n_waves = clampi(3 + int(floor(t * 3.0 + jitter)), 3, 6)
	var waves: Array = []
	var hazard: String = CHAPTER_HAZARDS[chapter_of(level) - 1]
	for w in range(n_waves):
		var form_rng := RandomNumberGenerator.new()
		form_rng.seed = level * 7919 + w * 31
		var form_jitter := 0.4 if form_rng.randi() % 2 == 1 else 0.0
		var n_forms := clampi(1 + int(floor(t * 2.0 + form_jitter)), 1, 3)
		var formations: Array = []
		for f in range(n_forms):
			var rng := RandomNumberGenerator.new()
			rng.seed = level * 7919 + w * 31 + f
			var unlocked: Array = _unlocked_patterns(level)
			var pattern := String(unlocked[rng.randi() % unlocked.size()])
			var enemy := _pick_enemy(chapter_of(level), rng)
			var count_jitter := 0.4 if rng.randi() % 2 == 1 else 0.0
			var count := clampi(3 + int(floor(t * 9.0 + count_jitter)), 3, 12)
			if boss:
				count = clampi(int(round(float(count) * 0.7)), 3, 12)
			formations.append({
				"enemy": enemy,
				"count": count,
				"pattern": pattern,
				"entry": _pick_entry(pattern, level, rng),
				"hp_mul": hp_mul_of(level),
			})
		var gap := 3.0 - 1.5 * t
		if hazard != "":
			gap += 0.5
		waves.append({"formations": formations, "gap": maxf(1.0, gap)})
	return waves

static func level_config(level: int) -> Dictionary:
	var lv := clampi(level, 1, MAX_LEVEL)
	var ch := chapter_of(lv)
	var boss := is_boss_level(lv)
	var cfg := {
		"level": lv,
		"chapter": ch,
		"theme": ch - 1,
		"hazard": CHAPTER_HAZARDS[ch - 1],
		"waves": _build_waves(lv, boss),
		"boss": boss_id_for(lv),
		"difficulty": difficulty_of(lv),
		"spawn_interval": spawn_interval_of(lv),
		"meteor_cap": meteor_cap_of(lv),
	}
	if boss:
		cfg["boss_hp_mul"] = boss_hp_mul(lv)
		cfg["boss_phases"] = boss_phases(lv)
	return cfg
