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
## Variety layer (w/variety_levels): 5 sub-biomes per chapter (10 levels
## each), 50 distinct scene names, unique level names, authored
## set-pieces (SET_PIECES) instead of random wave soup, 12 formation
## patterns, staggered formation delays, and a per-level modifier.
##
## Determinism: every discrete choice uses a RandomNumberGenerator seeded
## from the level number only. Never global randi()/randf().
## Headless-safe: pure data, no rendering server access.

const MAX_LEVEL := 500
const CHAPTER_COUNT := 10
const LEVELS_PER_CHAPTER := 50
const SUB_BIOMES_PER_CHAPTER := 5
const LEVELS_PER_SUB_BIOME := 10
const MAX_FORMATION_DELAY := 4.0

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

## 10 chapters x 5 sub-biomes, all 50 names distinct. Index [chapter-1][sub].
const SUB_BIOME_NAMES := [
	["Coral Verge", "Solar Lattice", "Amber Shallows", "Petal Drift", "First Light Reef"],
	["Asteroid Loom", "Comet Harbor", "Rust Belt Crossing", "Meteor Garden", "Orbiting Quarry"],
	["Sandglass Flats", "Grit Cathedral", "Tumbleweed Expanse", "Dustfall Market", "Static Dunes"],
	["Cinder Fields", "Ashen Choir", "Magma Veil", "Sparkfall Ridge", "Ember Orchard"],
	["Moonlit Court", "Gravity Well", "Ring Shadow", "Cloudspire", "Titan's Apron"],
	["Glacier Gate", "Icebloom Hollow", "Frozen Meridian", "Aurora Crack", "Snowglass Plain"],
	["Crucible Yard", "Lava Forge", "Slag Harbor", "Emberworks", "Molten Anvil"],
	["Neon Bazaar", "Circuit District", "Hologram Row", "Data Harbor", "Glowline Avenue"],
	["Chitin Gallery", "Brood Hollow", "Spore Cavern", "Hex Chamber", "Queen's Descent"],
	["Radiant Furnace", "Plasma Bloom", "Sunforge", "Corona Gate", "Crucible Heart"],
]

## Stage descriptor cycled by (level-1) % 10, so the 10 levels of a
## sub-biome each get a different descriptor.
const STAGE_DESCRIPTORS := [
	"Shallows", "Approach", "Crossing", "Vanguard", "Skirmish",
	"Frontier", "Escort", "Gauntlet", "Stronghold", "Finale",
]

const MODIFIERS := ["", "elite_guard", "meteor_surge", "salvage_run", "swarm_tide", "reinforced"]

## Authoritative enemy roster (docs/design/enemies.md section 1).
const ROSTER := [
	"simple", "weaver", "tank", "diver", "sniper", "kamikaze",
	"orbiter", "splitter", "bomber", "shielded", "turret",
	"carrier", "stealth", "lancer",
]
const PATTERNS := ["line", "vee", "column", "pincer", "swarm", "orbit",
	"diamond", "staircase", "arc", "escort", "stream", "twin_columns"]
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

## Per-sub-biome enemy weight multipliers applied on top of CHAPTER_MIXES
## (via _pick_enemy_sub and via set-piece selection weighting).
## sub 0 = light swarm, 1 = marksmen/snipers, 2 = heavies,
## 3 = mixed/hazards, 4 = elite escort. Missing keys default to 1.0.
const SUB_BIOME_ENEMY_WEIGHTS := [
	{"simple": 1.8, "weaver": 1.6, "diver": 1.4, "kamikaze": 1.2, "tank": 0.4, "shielded": 0.4, "carrier": 0.3, "turret": 0.5, "sniper": 0.6, "bomber": 0.5},
	{"sniper": 2.0, "lancer": 1.8, "turret": 1.6, "weaver": 1.2, "simple": 0.7, "tank": 0.6, "kamikaze": 0.5, "bomber": 0.6},
	{"tank": 2.0, "shielded": 1.8, "carrier": 1.6, "bomber": 1.4, "turret": 1.2, "simple": 0.6, "weaver": 0.6, "diver": 0.7, "sniper": 0.7},
	{"kamikaze": 1.8, "splitter": 1.6, "orbiter": 1.5, "bomber": 1.4, "diver": 1.3, "stealth": 1.2, "simple": 1.0, "tank": 0.8},
	{"stealth": 1.9, "turret": 1.6, "sniper": 1.5, "shielded": 1.5, "lancer": 1.4, "simple": 0.5, "weaver": 0.7, "kamikaze": 0.6, "diver": 0.8},
]

## Authored encounter archetypes. Each formation: enemy, base count
## (scaled by level t at build time), pattern, entry, optional delay
## (seconds, clamped to MAX_FORMATION_DELAY at build time).
const SET_PIECES := [
	{"name": "Dawn Line", "formations": [
		{"enemy": "simple", "count": 8, "pattern": "line", "entry": "top"}]},
	{"name": "Weaver Vee", "formations": [
		{"enemy": "weaver", "count": 7, "pattern": "vee", "entry": "top"}]},
	{"name": "Weaver Line", "formations": [
		{"enemy": "weaver", "count": 7, "pattern": "line", "entry": "top"}]},
	{"name": "Dawn Double", "formations": [
		{"enemy": "simple", "count": 4, "pattern": "line", "entry": "top"},
		{"enemy": "weaver", "count": 4, "pattern": "line", "entry": "top", "delay": 1.0}]},
	{"name": "Twin Dawn", "formations": [
		{"enemy": "simple", "count": 4, "pattern": "line", "entry": "top"},
		{"enemy": "weaver", "count": 4, "pattern": "vee", "entry": "top", "delay": 1.2}]},
	{"name": "Simple Swarm", "formations": [
		{"enemy": "simple", "count": 9, "pattern": "swarm", "entry": "top"}]},
	{"name": "Weaver Column", "formations": [
		{"enemy": "weaver", "count": 7, "pattern": "column", "entry": "left"}]},
	{"name": "Dawn Pincer", "formations": [
		{"enemy": "simple", "count": 7, "pattern": "pincer", "entry": "left"}]},
	{"name": "Diver Dive", "formations": [
		{"enemy": "diver", "count": 5, "pattern": "line", "entry": "top"},
		{"enemy": "simple", "count": 4, "pattern": "vee", "entry": "top", "delay": 1.0}]},
	{"name": "Sniper Alley", "formations": [
		{"enemy": "sniper", "count": 4, "pattern": "line", "entry": "top"},
		{"enemy": "simple", "count": 4, "pattern": "column", "entry": "left", "delay": 1.5}]},
	{"name": "Kamikaze Rush", "formations": [
		{"enemy": "kamikaze", "count": 6, "pattern": "swarm", "entry": "top"},
		{"enemy": "simple", "count": 4, "pattern": "line", "entry": "top", "delay": 0.8}]},
	{"name": "Tank Wall", "formations": [
		{"enemy": "tank", "count": 4, "pattern": "column", "entry": "top"},
		{"enemy": "simple", "count": 5, "pattern": "line", "entry": "top", "delay": 1.2}]},
	{"name": "Splitter Bloom", "formations": [
		{"enemy": "splitter", "count": 5, "pattern": "vee", "entry": "top"},
		{"enemy": "weaver", "count": 4, "pattern": "swarm", "entry": "top", "delay": 1.0}]},
	{"name": "Shielded Escort", "formations": [
		{"enemy": "shielded", "count": 4, "pattern": "escort", "entry": "top"},
		{"enemy": "simple", "count": 5, "pattern": "line", "entry": "top", "delay": 1.5}]},
	{"name": "Lancer Lance", "formations": [
		{"enemy": "lancer", "count": 4, "pattern": "staircase", "entry": "top"},
		{"enemy": "weaver", "count": 4, "pattern": "line", "entry": "top", "delay": 1.0}]},
	{"name": "Bomber Drop", "formations": [
		{"enemy": "bomber", "count": 4, "pattern": "arc", "entry": "top"},
		{"enemy": "simple", "count": 5, "pattern": "swarm", "entry": "top", "delay": 1.2}]},
	{"name": "Turret Nest", "formations": [
		{"enemy": "turret", "count": 4, "pattern": "twin_columns", "entry": "top"},
		{"enemy": "simple", "count": 5, "pattern": "line", "entry": "top", "delay": 1.0}]},
	{"name": "Stealth Veil", "formations": [
		{"enemy": "stealth", "count": 4, "pattern": "diamond", "entry": "top"},
		{"enemy": "weaver", "count": 4, "pattern": "vee", "entry": "top", "delay": 1.5}]},
	{"name": "Orbiter Ring", "formations": [
		{"enemy": "orbiter", "count": 5, "pattern": "orbit", "entry": "top"},
		{"enemy": "simple", "count": 4, "pattern": "line", "entry": "top", "delay": 1.0}]},
	{"name": "Carrier Drop", "formations": [
		{"enemy": "carrier", "count": 3, "pattern": "column", "entry": "top"},
		{"enemy": "diver", "count": 5, "pattern": "stream", "entry": "top", "delay": 1.2}]},
	{"name": "Heavy Convoy", "formations": [
		{"enemy": "tank", "count": 4, "pattern": "line", "entry": "top"},
		{"enemy": "shielded", "count": 4, "pattern": "column", "entry": "left", "delay": 1.5},
		{"enemy": "simple", "count": 5, "pattern": "swarm", "entry": "top", "delay": 2.2}]},
	{"name": "Elite Escort", "formations": [
		{"enemy": "stealth", "count": 3, "pattern": "escort", "entry": "top"},
		{"enemy": "sniper", "count": 4, "pattern": "line", "entry": "top", "delay": 1.2},
		{"enemy": "turret", "count": 3, "pattern": "twin_columns", "entry": "top", "delay": 2.0}]},
]

## 3-4 signature archetypes per chapter (weighted x3 in selection).
const CHAPTER_SIGNATURES := [
	["Dawn Line", "Weaver Vee", "Twin Dawn", "Simple Swarm"],
	["Diver Dive", "Sniper Alley", "Kamikaze Rush", "Dawn Line"],
	["Tank Wall", "Splitter Bloom", "Diver Dive", "Simple Swarm"],
	["Shielded Escort", "Lancer Lance", "Tank Wall", "Weaver Vee"],
	["Bomber Drop", "Tank Wall", "Splitter Bloom", "Diver Dive"],
	["Turret Nest", "Stealth Veil", "Orbiter Ring", "Elite Escort"],
	["Carrier Drop", "Heavy Convoy", "Turret Nest", "Stealth Veil"],
	["Elite Escort", "Carrier Drop", "Heavy Convoy", "Orbiter Ring"],
	["Heavy Convoy", "Elite Escort", "Bomber Drop", "Turret Nest"],
	["Elite Escort", "Heavy Convoy", "Carrier Drop", "Bomber Drop"],
]

static var _lead_cache: Dictionary = {}

static func level_count() -> int:
	return MAX_LEVEL

static func chapter_count() -> int:
	return CHAPTER_COUNT

static func levels_per_chapter() -> int:
	return LEVELS_PER_CHAPTER

static func chapter_of(level: int) -> int:
	return clampi((clampi(level, 1, MAX_LEVEL) - 1) / LEVELS_PER_CHAPTER + 1, 1, CHAPTER_COUNT)

static func sub_biome_of(level: int) -> int:
	return clampi(((clampi(level, 1, MAX_LEVEL) - 1) % LEVELS_PER_CHAPTER) / LEVELS_PER_SUB_BIOME, 0, SUB_BIOMES_PER_CHAPTER - 1)

static func scene_of(level: int) -> int:
	return (chapter_of(level) - 1) * SUB_BIOMES_PER_CHAPTER + sub_biome_of(level)

static func sub_biome_name(chapter: int, sub: int) -> String:
	return String(SUB_BIOME_NAMES[clampi(chapter, 1, CHAPTER_COUNT) - 1][clampi(sub, 0, SUB_BIOMES_PER_CHAPTER - 1)])

static func scene_name(level: int) -> String:
	return sub_biome_name(chapter_of(level), sub_biome_of(level))

static func stage_descriptor(level: int) -> String:
	return String(STAGE_DESCRIPTORS[(clampi(level, 1, MAX_LEVEL) - 1) % STAGE_DESCRIPTORS.size()])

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
	return "%s  %s - %s" % [code, scene_name(level), stage_descriptor(level)]

static func modifier_of(level: int) -> String:
	var lv := clampi(level, 1, MAX_LEVEL)
	if lv <= 5:
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = lv * 104729 + 13
	if rng.randf() >= 0.35:
		return ""
	var non_empty: Array = MODIFIERS.slice(1)
	return String(non_empty[rng.randi() % non_empty.size()])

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
		return ["line", "vee", "column", "pincer", "swarm", "diamond", "staircase"]
	if level >= 25:
		return ["line", "vee", "column", "pincer"]
	if level >= 10:
		return ["line", "vee", "column"]
	if level >= 5:
		return ["line", "vee"]
	return ["line"]

static func _pattern_unlocked(pattern: String, level: int) -> bool:
	return _unlocked_patterns(level).has(pattern)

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
	return _pick_enemy_sub(chapter, 0, rng)

static func _pick_enemy_sub(chapter: int, sub: int, rng: RandomNumberGenerator) -> String:
	var mix: Dictionary = CHAPTER_MIXES[clampi(chapter, 1, CHAPTER_COUNT) - 1]
	var sub_weights: Dictionary = SUB_BIOME_ENEMY_WEIGHTS[clampi(sub, 0, SUB_BIOMES_PER_CHAPTER - 1)]
	var total := 0.0
	for key in mix.keys():
		total += maxf(0.0, float(mix[key]) * float(sub_weights.get(String(key), 1.0)))
	if total <= 0.0:
		return "simple"
	var roll := rng.randf() * total
	for key in mix.keys():
		roll -= maxf(0.0, float(mix[key]) * float(sub_weights.get(String(key), 1.0)))
		if roll <= 0.0:
			return String(key)
	return "simple"

static func _set_piece_by_name(piece_name: String) -> Dictionary:
	for piece in SET_PIECES:
		if String(piece.get("name", "")) == piece_name:
			return piece
	return {}

static func _archetype_eligible(piece_name: String, chapter: int, level: int) -> bool:
	var piece := _set_piece_by_name(piece_name)
	if piece.is_empty():
		return false
	var mix: Dictionary = CHAPTER_MIXES[clampi(chapter, 1, CHAPTER_COUNT) - 1]
	for formation in piece.get("formations", []):
		if not mix.has(String(formation.get("enemy", ""))):
			return false
		if not _pattern_unlocked(String(formation.get("pattern", "")), level):
			return false
	return true

static func _archetype_weight(piece_name: String, chapter: int, sub: int) -> float:
	var weight := 1.0
	if (CHAPTER_SIGNATURES[clampi(chapter, 1, CHAPTER_COUNT) - 1] as Array).has(piece_name):
		weight *= 3.0
	var piece := _set_piece_by_name(piece_name)
	var sub_weights: Dictionary = SUB_BIOME_ENEMY_WEIGHTS[clampi(sub, 0, SUB_BIOMES_PER_CHAPTER - 1)]
	var mult_sum := 0.0
	var mult_n := 0
	for formation in piece.get("formations", []):
		mult_sum += float(sub_weights.get(String(formation.get("enemy", "")), 1.0))
		mult_n += 1
	if mult_n > 0:
		weight *= clampf(mult_sum / float(mult_n), 0.4, 2.5)
	return weight

static func _weighted_archetype_pick(rng: RandomNumberGenerator, chapter: int, sub: int, level: int, excluded: Array) -> String:
	var candidates: Array = []
	var weights: Array = []
	var total := 0.0
	for piece in SET_PIECES:
		var piece_name := String(piece.get("name", ""))
		if excluded.has(piece_name):
			continue
		if not _archetype_eligible(piece_name, chapter, level):
			continue
		var w := _archetype_weight(piece_name, chapter, sub)
		candidates.append(piece_name)
		weights.append(w)
		total += w
	if candidates.is_empty():
		return ""
	var roll := rng.randf() * total
	for i in range(candidates.size()):
		roll -= float(weights[i])
		if roll <= 0.0:
			return String(candidates[i])
	return String(candidates[candidates.size() - 1])

static func _lead_archetype(level: int) -> String:
	var lv := clampi(level, 1, MAX_LEVEL)
	for l in range(1, lv + 1):
		if _lead_cache.has(l):
			continue
		var excluded: Array = []
		if l > 1 and _lead_cache.has(l - 1):
			excluded.append(String(_lead_cache[l - 1]))
		var rng := RandomNumberGenerator.new()
		rng.seed = l * 7919 + 101
		var pick := _weighted_archetype_pick(rng, chapter_of(l), sub_biome_of(l), l, excluded)
		if pick == "":
			pick = "Dawn Line"
		_lead_cache[l] = pick
	return String(_lead_cache.get(lv, "Dawn Line"))

static func _wave_count(level: int, boss: bool) -> int:
	var t := float(level - 1) / 499.0
	var count_rng := RandomNumberGenerator.new()
	count_rng.seed = level
	var jitter := 0.4 if count_rng.randi() % 2 == 1 else 0.0
	if boss:
		return clampi(2 + int(floor(t * 1.0 + jitter)), 2, 3)
	return clampi(3 + int(floor(t * 3.0 + jitter)), 3, 6)

static func _select_set_pieces(level: int, boss: bool, n_waves: int) -> Array:
	var chapter := chapter_of(level)
	var sub := sub_biome_of(level)
	var t := float(level - 1) / 499.0
	var n_sp: int
	if boss:
		n_sp = clampi(n_waves, 2, 3)
	else:
		var rng0 := RandomNumberGenerator.new()
		rng0.seed = level * 104729 + 7
		var jitter := 0.4 if rng0.randi() % 2 == 1 else 0.0
		n_sp = clampi(2 + int(floor(t * 2.0 + jitter)), 2, 4)
		n_sp = mini(n_sp, n_waves)
	var lead := _lead_archetype(level)
	var selected: Array = [lead]
	var rng := RandomNumberGenerator.new()
	rng.seed = level * 7919 + 202
	for _attempt in range(12):
		var trial: Array = [lead]
		while trial.size() < n_sp:
			var pick := _weighted_archetype_pick(rng, chapter, sub, level, trial)
			if pick == "":
				break
			trial.append(pick)
		selected = trial
		var total_forms := 0
		for piece_name in selected:
			total_forms += int(_set_piece_by_name(String(piece_name)).get("formations", []).size())
		if total_forms >= n_waves or _attempt == 11:
			break
	return selected

static func _instantiate_set_piece(piece_name: String, level: int, boss: bool, rng: RandomNumberGenerator) -> Array:
	var piece := _set_piece_by_name(piece_name)
	var t := float(level - 1) / 499.0
	var out: Array = []
	for template in piece.get("formations", []):
		var base_count := int(template.get("count", 4))
		var jitter := 1 if rng.randi() % 3 == 2 else (-1 if rng.randi() % 3 == 0 else 0)
		var count: int
		if boss:
			count = clampi(int(round(float(base_count) * (1.1 + 0.7 * t) * 0.7)) + jitter, 3, 12)
		else:
			count = clampi(int(round(float(base_count) * (1.5 + 1.2 * t))) + jitter, 3, 12)
		out.append({
			"enemy": String(template.get("enemy", "simple")),
			"count": count,
			"pattern": String(template.get("pattern", "line")),
			"entry": String(template.get("entry", "top")),
			"hp_mul": hp_mul_of(level),
			"delay": clampf(float(template.get("delay", 0.0)), 0.0, MAX_FORMATION_DELAY),
		})
	return out

static func _build_waves(level: int, boss: bool) -> Array:
	var n_waves := _wave_count(level, boss)
	var selected := _select_set_pieces(level, boss, n_waves)
	var flat: Array = []
	for sp_idx in range(selected.size()):
		var rng := RandomNumberGenerator.new()
		rng.seed = level * 7919 + sp_idx * 31 + 7
		for formation in _instantiate_set_piece(String(selected[sp_idx]), level, boss, rng):
			flat.append(formation)
	while flat.size() < n_waves:
		var clone: Dictionary = (flat[0] as Dictionary).duplicate()
		clone["delay"] = 1.0
		flat.append(clone)
	var hazard: String = CHAPTER_HAZARDS[chapter_of(level) - 1]
	var t := float(level - 1) / 499.0
	var waves: Array = []
	var base_chunk := flat.size() / n_waves
	var rem := flat.size() % n_waves
	var cursor := 0
	for w in range(n_waves):
		var chunk_size := base_chunk + (1 if w < rem else 0)
		var chunk: Array = []
		for i in range(chunk_size):
			chunk.append(flat[cursor])
			cursor += 1
		var gap := 3.0 - 1.5 * t
		if hazard != "":
			gap += 0.5
		waves.append({"formations": chunk, "gap": maxf(1.0, gap)})
	return waves

static func level_config(level: int) -> Dictionary:
	var lv := clampi(level, 1, MAX_LEVEL)
	var ch := chapter_of(lv)
	var boss := is_boss_level(lv)
	var cfg := {
		"level": lv,
		"chapter": ch,
		"sub_biome": sub_biome_of(lv),
		"scene": scene_of(lv),
		"scene_name": scene_name(lv),
		"theme": ch - 1,
		"hazard": CHAPTER_HAZARDS[ch - 1],
		"waves": _build_waves(lv, boss),
		"set_pieces": _select_set_pieces(lv, boss, _wave_count(lv, boss)),
		"modifier": modifier_of(lv),
		"boss": boss_id_for(lv),
		"difficulty": difficulty_of(lv),
		"spawn_interval": spawn_interval_of(lv),
		"meteor_cap": meteor_cap_of(lv),
	}
	if boss:
		cfg["boss_hp_mul"] = boss_hp_mul(lv)
		cfg["boss_phases"] = boss_phases(lv)
	return cfg
