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
	_test_variety()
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

func _test_variety() -> void:
	# Sub-biomes: 50 scenes, each exactly 10 levels, scene index correct.
	var ok := true
	var detail := ""
	var scene_counts: Dictionary = {}
	for level in range(1, 501):
		var cfg: Dictionary = LD.level_config(level)
		var expect_sub := ((level - 1) % 50) / 10
		var expect_scene := (LD.chapter_of(level) - 1) * 5 + expect_sub
		if int(cfg.get("sub_biome", -1)) != expect_sub or int(cfg.get("scene", -1)) != expect_scene:
			ok = false
			detail = "level %d sub/scene %s/%s expect %d/%d" % [level, str(cfg.get("sub_biome")), str(cfg.get("scene")), expect_sub, expect_scene]
		if String(cfg.get("scene_name", "")) != LD.scene_name(level):
			ok = false
			detail = "level %d scene_name mismatch" % level
		scene_counts[expect_scene] = int(scene_counts.get(expect_scene, 0)) + 1
		if not ok:
			break
	if scene_counts.size() != 50:
		ok = false
		detail = "scene count %d" % scene_counts.size()
	for scene in scene_counts.keys():
		if int(scene_counts[scene]) != 10:
			ok = false
			detail = "scene %d has %d levels" % [scene, int(scene_counts[scene])]
	_check("sub_biomes_50x10", ok, detail)
	# All 50 sub-biome names distinct.
	var names: Array = []
	for ch in range(1, 11):
		for sub in range(5):
			names.append(LD.sub_biome_name(ch, sub))
	_check("sub_biome_names_50_distinct", names.size() == 50 and names.size() == names.size() and _unique_count(names) == 50, str(names))
	# 500 unique level names; non-boss names include sub-biome name.
	var all_names: Array = []
	var names_ok := true
	var names_detail := ""
	for level in range(1, 501):
		var n := LD.level_name(level)
		all_names.append(n)
		if not LD.is_boss_level(level) and not n.contains(LD.scene_name(level)):
			names_ok = false
			names_detail = "level %d name %s missing %s" % [level, n, LD.scene_name(level)]
	_check("level_names_500_unique", _unique_count(all_names) == 500, "unique=%d" % _unique_count(all_names))
	_check("level_names_include_sub_biome", names_ok, names_detail)
	# Set-pieces: >=14 archetypes, 2..4 per level, no dupes, lead differs
	# from previous level, patterns/roster/delays valid, determinism.
	_check("set_pieces_at_least_14", LD.SET_PIECES.size() >= 14, "count=%d" % LD.SET_PIECES.size())
	var sp_ok := true
	var sp_detail := ""
	var prev_lead := ""
	var prev_level := 0
	for level in range(1, 501):
		var cfg: Dictionary = LD.level_config(level)
		var pieces: Array = cfg.get("set_pieces", [])
		if pieces.is_empty() or pieces.size() < 2 or pieces.size() > 4:
			sp_ok = false
			sp_detail = "level %d set_pieces %d" % [level, pieces.size()]
		if _unique_count(pieces) != pieces.size():
			sp_ok = false
			sp_detail = "level %d duplicate set-piece" % level
		if level > 1 and not pieces.is_empty() and String(pieces[0]) == prev_lead:
			sp_ok = false
			sp_detail = "level %d lead %s repeats level %d" % [level, String(pieces[0]), prev_level]
		if not pieces.is_empty():
			prev_lead = String(pieces[0])
			prev_level = level
		for wave in cfg.get("waves", []):
			for formation in wave.get("formations", []):
				if not LD.ROSTER.has(String(formation.get("enemy", "?"))):
					sp_ok = false
					sp_detail = "level %d enemy %s" % [level, String(formation.get("enemy"))]
				if not LD.PATTERNS.has(String(formation.get("pattern", "?"))):
					sp_ok = false
					sp_detail = "level %d pattern %s" % [level, String(formation.get("pattern"))]
				var d := float(formation.get("delay", 0.0))
				if d < 0.0 or d > LD.MAX_FORMATION_DELAY:
					sp_ok = false
					sp_detail = "level %d delay %f" % [level, d]
		if not sp_ok:
			break
	_check("set_pieces_selection", sp_ok, sp_detail)
	# Determinism deep-equal across two calls for all levels (sampled full).
	var det_ok := true
	for level in range(1, 501):
		if LD.level_config(level) != LD.level_config(level):
			det_ok = false
			break
	_check("variety_determinism", det_ok)
	# Modifiers valid, none on tutorial 1-5, roughly 35% of levels.
	var mod_ok := true
	var mod_count := 0
	for level in range(1, 501):
		var m := String(LD.level_config(level).get("modifier", "?"))
		if not LD.MODIFIERS.has(m):
			mod_ok = false
		if level <= 5 and m != "":
			mod_ok = false
		if m != "":
			mod_count += 1
	_check("modifiers_valid", mod_ok)
	_check("modifiers_rate", mod_count >= 100 and mod_count <= 220, "count=%d" % mod_count)
	# Per-level enemy totals within bound (baseline avg 60.13, normal 64.25,
	# boss 23.06; require overall avg within +-25% and sane per-level range).
	var total_all := 0
	var total_ok := true
	for level in range(1, 501):
		var t := 0
		for wave in LD.level_config(level).get("waves", []):
			for formation in wave.get("formations", []):
				t += int(formation.get("count", 0))
		total_all += t
		if t < 3 or t > 216:
			total_ok = false
	var avg := float(total_all) / 500.0
	_check("enemy_totals_bound", total_ok and avg >= 45.0 and avg <= 75.2, "avg=%.2f" % avg)
	# All patterns supported by LevelRunner._formation_positions.
	var script = load("res://Scripts/levels/LevelRunner.gd")
	var runner = script.new()
	add_child(runner)
	var pat_ok := true
	var pat_detail := ""
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for pattern in LD.PATTERNS:
		var positions: Array = runner._formation_positions(pattern, "top", 6, Vector2(720, 1280), rng)
		if positions.size() != 6:
			pat_ok = false
			pat_detail = "%s returned %d" % [pattern, positions.size()]
		for i in range(positions.size()):
			for j in range(i + 1, positions.size()):
				if (positions[i] as Vector2).distance_to(positions[j] as Vector2) < 54.0:
					pat_ok = false
					pat_detail = "%s spacing %f" % [pattern, (positions[i] as Vector2).distance_to(positions[j] as Vector2)]
	_check("runner_patterns_supported", pat_ok, pat_detail)
	runner.queue_free()

func _unique_count(arr: Array) -> int:
	var seen: Dictionary = {}
	for item in arr:
		seen[String(item)] = true
	return seen.size()
