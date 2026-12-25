extends RefCounted
class_name SaveData
## Persistent player progress for the 500-level campaign (008-shmup raiden
## rebuild). Single JSON file at user://shmup_save.json.
##
## Schema (all fields optional on load; missing keys fall back to defaults):
##   {
##     "unlocked": int,        # highest unlocked level, 1..500 (default 1)
##     "best": {"<level>": int},  # best score per cleared level
##     "stars": {"<level>": int}, # 0..3 stars per cleared level
##     "lives_bonus": int,     # reserved for future meta upgrades
##     "weapon": String,       # last equipped weapon id (cosmetic default)
##   }
##
## Headless-safe: file IO only, no rendering server access.

const SAVE_PATH := "user://shmup_save.json"
const MAX_LEVEL := 500

static func default_save() -> Dictionary:
	return {
		"unlocked": 1,
		"best": {},
		"stars": {},
		"lives_bonus": 0,
		"weapon": "vulcan",
	}

static func load_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return default_save()
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return default_save()
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return default_save()
	var data := default_save()
	for key in parsed.keys():
		if data.has(key):
			data[key] = parsed[key]
	# Type-guard the fields an external edit could corrupt. NOTE: Godot 4.7
	# JSON.parse_string returns every number as FLOAT, so int fields must
	# accept TYPE_FLOAT and be cast (integration fix, 2026-12-25).
	if typeof(data["unlocked"]) != TYPE_INT and typeof(data["unlocked"]) != TYPE_FLOAT:
		data["unlocked"] = 1
	data["unlocked"] = clampi(int(data["unlocked"]), 1, MAX_LEVEL)
	if typeof(data["best"]) != TYPE_DICTIONARY:
		data["best"] = {}
	if typeof(data["stars"]) != TYPE_DICTIONARY:
		data["stars"] = {}
	if typeof(data["lives_bonus"]) != TYPE_INT and typeof(data["lives_bonus"]) != TYPE_FLOAT:
		data["lives_bonus"] = 0
	data["lives_bonus"] = int(data["lives_bonus"])
	if typeof(data["weapon"]) != TYPE_STRING:
		data["weapon"] = "vulcan"
	return data

static func save(data: Dictionary) -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "  "))
	f.close()

static func is_unlocked(level: int) -> bool:
	return level >= 1 and level <= load_save()["unlocked"]

static func mark_cleared(level: int, score: int, stars: int = 0) -> void:
	var data := load_save()
	var key := str(level)
	if int(data["best"].get(key, 0)) < score:
		data["best"][key] = score
	data["stars"][key] = maxi(int(data["stars"].get(key, 0)), clampi(stars, 0, 3))
	data["unlocked"] = clampi(maxi(int(data["unlocked"]), level + 1), 1, MAX_LEVEL)
	save(data)

static func best_score(level: int) -> int:
	return int(load_save()["best"].get(str(level), 0))

static func stars(level: int) -> int:
	return int(load_save()["stars"].get(str(level), 0))

static func reset() -> void:
	save(default_save())
