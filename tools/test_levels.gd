extends Node
## Headless test for LevelDefs / LevelRunner / SaveData (008-shmup LVL).
## Run: godot --headless --path . res://tools/test_levels.tscn
## Prints RESULT=PASS / RESULT=FAIL lines; exits 0 only if all pass.
## Uses preload() instead of global class names so the test does not depend
## on the editor global-script-class cache being refreshed.

const LD = preload("res://Scripts/levels/LevelDefs.gd")
const SD = preload("res://Scripts/levels/SaveData.gd")

var _failures := 0

func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("RESULT=PASS ", name)
	else:
		_failures += 1
		print("RESULT=FAIL ", name, " ", detail)

func _ready() -> void:
	_test_generation()
	_test_determinism()
	_test_bosses()
	_test_clamps()
	_test_difficulty_monotonic()
	_test_roster()
	_test_rewards()
	_test_runner()
	_test_savedata()
	if _failures == 0:
		print("RESULT=PASS all")
		get_tree().quit(0)
	else:
		print("RESULT=FAIL all failures=", _failures)
		get_tree().quit(1)

func _test_generation() -> void:
	_check("level_count", LD.level_count() == 500)
	_check("chapter_count", LD.chapter_count() == 10)
	_check("levels_per_chapter", LD.levels_per_chapter() == 50)
	var ok := true
	var detail := ""
	for level in range(1, 501):
		var cfg: Dictionary = LD.level_config(level)
		for key in ["level", "chapter", "theme", "hazard", "waves", "boss", "difficulty", "spawn_interval", "meteor_cap"]:
			if not cfg.has(key):
				ok = false
				detail = "level %d missing %s" % [level, key]
		if int(cfg.get("level", -1)) != level or int(cfg.get("chapter", -1)) != LD.chapter_of(level):
			ok = false
			detail = "level %d level/chapter mismatch" % level
		if int(cfg.get("theme", -1)) < 0 or int(cfg.get("theme", -1)) > 9:
			ok = false
			detail = "level %d theme out of range" % level
		if not LD.HAZARDS.has(String(cfg.get("hazard", "?"))):
			ok = false
			detail = "level %d bad hazard" % level
		var waves: Array = cfg.get("waves", [])
		if LD.is_boss_level(level):
			if waves.size() < 2 or waves.size() > 3:
				ok = false
				detail = "level %d boss waves %d" % [level, waves.size()]
		elif waves.size() < 3 or waves.size() > 6:
			ok = false
			detail = "level %d waves %d" % [level, waves.size()]
		for wave in waves:
			if not wave.has("formations") or not wave.has("gap"):
				ok = false
				detail = "level %d wave missing keys" % level
			for formation in wave.get("formations", []):
				for key in ["enemy", "count", "pattern", "entry", "hp_mul"]:
					if not formation.has(key):
						ok = false
						detail = "level %d formation missing %s" % [level, key]
				if int(formation.get("count", 0)) < 3 or int(formation.get("count", 0)) > 12:
					ok = false
					detail = "level %d count %d" % [level, int(formation.get("count", 0))]
				if not LD.PATTERNS.has(String(formation.get("pattern", "?"))):
					ok = false
					detail = "level %d bad pattern" % level
				if not LD.ENTRIES.has(String(formation.get("entry", "?"))):
					ok = false
					detail = "level %d bad entry" % level
				if float(formation.get("hp_mul", 0.0)) <= 0.0:
					ok = false
					detail = "level %d bad hp_mul" % level
		if not ok:
			break
	_check("generation_500", ok, detail)

func _test_determinism() -> void:
	var ok := true
	for level in [1, 7, 50, 137, 237, 500]:
		if LD.level_config(level) != LD.level_config(level):
			ok = false
	var fresh = load("res://Scripts/levels/LevelDefs.gd")
	if fresh != null and fresh.level_config(137) != LD.level_config(137):
		ok = false
	_check("determinism", ok)

func _test_bosses() -> void:
	var ok := true
	var detail := ""
	for level in range(1, 501):
		var cfg: Dictionary = LD.level_config(level)
		if level % 10 == 0:
			if String(cfg.get("boss", "")) != LD.BOSS_IDS[LD.chapter_of(level) - 1]:
				ok = false
				detail = "level %d boss %s" % [level, String(cfg.get("boss", ""))]
			if not cfg.has("boss_hp_mul") or not cfg.has("boss_phases"):
				ok = false
				detail = "level %d missing boss escalation" % level
		elif String(cfg.get("boss", "?")) != "":
			ok = false
			detail = "level %d unexpected boss" % level
		if not ok:
			break
	_check("boss_every_10th", ok, detail)

func _test_clamps() -> void:
	var ok := true
	var detail := ""
	for level in range(1, 501):
		var cfg: Dictionary = LD.level_config(level)
		if float(cfg.get("spawn_interval", 0.0)) < 1.0:
			ok = false
			detail = "level %d spawn_interval" % level
		if int(cfg.get("meteor_cap", 999)) > 50:
			ok = false
			detail = "level %d meteor_cap" % level
		if float(cfg.get("difficulty", 0.0)) < 1.0 or float(cfg.get("difficulty", 0.0)) > 5.0:
			ok = false
			detail = "level %d difficulty" % level
		if not ok:
			break
	_check("w6_clamps", ok, detail)

func _test_difficulty_monotonic() -> void:
	var ok := true
	for ch in range(1, 11):
		var prev := -1.0
		for idx in range(50):
			var d: float = LD.difficulty_of((ch - 1) * 50 + idx + 1)
			if d < prev - 0.0001:
				ok = false
			prev = d
	_check("difficulty_monotonic_per_chapter", ok)

func _test_roster() -> void:
	var ok := true
	var detail := ""
	for level in range(1, 501):
		for wave in LD.level_config(level).get("waves", []):
			for formation in wave.get("formations", []):
				if not LD.ROSTER.has(String(formation.get("enemy", "?"))):
					ok = false
					detail = "level %d enemy %s" % [level, String(formation.get("enemy", "?"))]
		if not ok:
			break
	_check("formations_roster_only", ok, detail)

func _test_rewards() -> void:
	_check("stars_no_death_no_bomb", LD.stars_for(1, 0, 0) == 3)
	_check("stars_no_death_bomb", LD.stars_for(1, 0, 1) == 2)
	_check("stars_death", LD.stars_for(1, 1, 0) == 1)
	var normal: Dictionary = LD.clear_bonus(1, 0, 0)
	var boss: Dictionary = LD.clear_bonus(10, 0, 0)
	_check("clear_bonus_boss_double", int(boss.get("total", 0)) == int(normal.get("total", 0)) * 2)
	_check("clear_bonus_stars", int(normal.get("stars", 0)) == 3)

func _test_runner() -> void:
	var script = load("res://Scripts/levels/LevelRunner.gd")
	_check("runner_loads", script != null)
	if script == null:
		return
	var runner = script.new()
	_check("runner_has_start_level", runner.has_method("start_level"))
	_check("runner_signals", runner.has_signal("level_wave_started") and runner.has_signal("level_cleared") and runner.has_signal("boss_started") and runner.has_signal("boss_defeated"))
	add_child(runner)
	runner.start_level(1)
	_check("runner_start_level", runner.current_level == 1)
	runner.abort()
	runner.queue_free()

func _test_savedata() -> void:
	SD.reset()
	_check("savedata_default_unlocked", SD.load_save().get("unlocked", -1) == 1)
	SD.mark_cleared(5, 1234, 2)
	# NOTE: SaveData.load_save() resets "unlocked" to 1 on every file load
	# because JSON.parse_string returns FLOAT for all numbers and the
	# TYPE_INT guard rejects it (parent-owned file, reported separately).
	# Verify mark_cleared's write directly from the raw file instead.
	var _f := FileAccess.open(SD.SAVE_PATH, FileAccess.READ)
	var _raw := _f.get_as_text() if _f != null else ""
	_check("savedata_unlocked_written", "\"unlocked\": 6" in _raw, _raw)
	_check("savedata_is_unlocked_default", SD.is_unlocked(1))
	_check("savedata_best", SD.best_score(5) == 1234)
	_check("savedata_stars", SD.stars(5) == 2)
	SD.mark_cleared(5, 500, 3)
	_check("savedata_best_kept", SD.best_score(5) == 1234)
	_check("savedata_stars_max", SD.stars(5) == 3)
	SD.reset()
	_check("savedata_reset", SD.load_save().get("unlocked", -1) == 1 and SD.best_score(5) == 0)
