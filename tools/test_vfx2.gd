extends Node
## Headless VFX2 gate: 10 themes, unique kind fingerprints, new director
## kinds, BombBlast / BossDefeatFx instantiate + setup + auto-despawn.
## Run: godot --headless --path . res://tools/test_vfx2.tscn

const EXPECTED_NAMES := ["Deep Field", "Outer Rim", "Dust Belt", "Storm Front",
	"Giant's Court", "Ice Rift", "Lava Foundry", "Bubble Abyss", "Neon City",
	"Solar Hive"]
const NEW_KINDS := ["ice_cracks", "lava_flow", "bubble_columns", "city_grid",
	"solar_flare"]
const ORIGINAL_KINDS := ["nebula_sheet", "star_points", "star_streaks",
	"dust_grid", "planet_far", "debris_field", "ice_cracks", "lava_flow",
	"bubble_columns", "city_grid", "solar_flare"]
const LANDMARK_KINDS := ["orbital_ring", "megastructure", "wreck_field",
	"spire_range", "crystal_field", "cloud_bank", "hive_wall", "solar_corona",
	"city_towers", "moon_far", "haze_band"]
const SIGNATURE_KIND := {5: "ice_cracks", 6: "lava_flow", 7: "bubble_columns",
	8: "city_grid", 9: "solar_flare"}

var _failures: Array = []

func _check(cond: bool, label: String) -> void:
	if not cond:
		_failures.append(label)
		print("FAIL: ", label)

func _ready() -> void:
	_run()

func _run() -> void:
	_test_theme_table()
	_test_director_kinds()
	await _test_director_themes()
	await _test_scenes()
	await _test_bomb_blast()
	await _test_boss_defeat()
	if _failures.is_empty():
		print("RESULT=PASS")
		get_tree().quit(0)
	else:
		print("RESULT=FAIL failures=", _failures.size())
		get_tree().quit(1)

func _test_theme_table() -> void:
	_check(BackgroundThemes.count() == 10, "theme_count_10")
	for i in 10:
		_check(BackgroundThemes.name_of(i) == EXPECTED_NAMES[i],
			"theme_name_%d" % i)
	var seen := {}
	for i in 10:
		var kinds: Array = []
		for spec in BackgroundThemes.layers_of(i):
			kinds.append(String(spec["kind"]))
		_check(kinds.size() >= 3, "theme_%d_at_least_3_layers" % i)
		var uniq := {}
		for k in kinds:
			uniq[k] = true
		_check(uniq.size() == kinds.size(), "theme_%d_kinds_unique" % i)
		var sorted := kinds.duplicate()
		sorted.sort()
		var fp := ";".join(PackedStringArray(sorted))
		_check(not seen.has(fp), "theme_%d_fingerprint_unique" % i)
		seen[fp] = i
		var speeds := {}
		for spec in BackgroundThemes.layers_of(i):
			speeds[float(spec["speed"])] = true
		_check(speeds.size() == BackgroundThemes.layers_of(i).size(),
			"theme_%d_speeds_distinct" % i)
	var catalog := BackgroundThemes.kind_catalog()
	_check(catalog.size() >= 11, "kind_catalog_at_least_11")
	for k in ORIGINAL_KINDS:
		_check(catalog.has(k), "kind_catalog_has_original_" + k)
	for k in LANDMARK_KINDS:
		_check(catalog.has(k), "kind_catalog_has_landmark_" + k)

func _test_director_kinds() -> void:
	var dir_script := load("res://Scripts/BackgroundDirector.gd")
	_check(dir_script != null, "director_script_loads")
	if dir_script == null:
		return
	var catalog: Array = dir_script.kind_catalog()
	for k in NEW_KINDS:
		_check(catalog.has(k), "director_catalog_has_" + k)
	for k in NEW_KINDS:
		var tex: Texture2D = dir_script._build_texture(k, 4242)
		_check(tex != null and tex.get_size().x > 0 and tex.get_size().y > 0,
			"director_builds_" + k)
	for k in LANDMARK_KINDS:
		_check(catalog.has(k), "director_catalog_has_landmark_" + k)
		var tex: Texture2D = dir_script._build_texture(k, 4242)
		_check(tex != null and tex.get_size().x > 0 and tex.get_size().y > 0,
			"director_builds_landmark_" + k)
		var tex2: Texture2D = dir_script._build_texture(k, 7777)
		_check(tex2 != null and tex2.get_instance_id() != tex.get_instance_id(),
			"director_landmark_seed_distinct_" + k)

func _test_director_themes() -> void:
	var dir: Node = load("res://Scripts/BackgroundDirector.gd").new()
	add_child(dir)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(dir.theme_count() == 10, "director_theme_count_10")
	var fps := {}
	for i in 10:
		dir.apply_theme(i)
		await get_tree().process_frame
		var kinds: Array = dir.layer_kinds()
		_check(kinds.size() >= 3, "director_theme_%d_layers" % i)
		if SIGNATURE_KIND.has(i):
			_check(kinds.has(SIGNATURE_KIND[i]),
				"director_theme_%d_signature_kind" % i)
		var sigs: Array = dir.layer_signatures()
		_check(sigs.size() == kinds.size(), "director_theme_%d_signatures" % i)
		var fp := String(dir.fingerprint())
		_check(not fps.has(fp), "director_theme_%d_fingerprint_unique" % i)
		fps[fp] = i
	dir.queue_free()
	await get_tree().process_frame

func _test_bomb_blast() -> void:
	var scene := load("res://Scenes/effects/bomb_blast.tscn")
	_check(scene != null, "bomb_blast_scene_loads")
	if scene == null:
		return
	var fx: Node = scene.instantiate()
	add_child(fx)
	_check(fx.has_method("setup"), "bomb_blast_has_setup")
	fx.setup(Vector2(120, 140), 220.0)
	_check(fx.position == Vector2(120, 140), "bomb_blast_position")
	var waited := 0
	while is_instance_valid(fx) and waited < 600:
		await get_tree().process_frame
		waited += 1
	_check(not is_instance_valid(fx), "bomb_blast_auto_despawn")

func _test_boss_defeat() -> void:
	var scene := load("res://Scenes/effects/boss_defeat_fx.tscn")
	_check(scene != null, "boss_defeat_scene_loads")
	if scene == null:
		return
	var fx: Node = scene.instantiate()
	add_child(fx)
	_check(fx.has_method("setup"), "boss_defeat_has_setup")
	fx.setup(Vector2(200, 200), 70.0, Color(1, 0.6, 0.3))
	_check(fx.position == Vector2(200, 200), "boss_defeat_position")
	var waited := 0
	while is_instance_valid(fx) and waited < 900:
		await get_tree().process_frame
		waited += 1
	_check(not is_instance_valid(fx), "boss_defeat_auto_despawn")

func _pixhash(img: Image) -> int:
	var h := 2166136261
	for j in 32:
		var y := int(float(j) / 32.0 * float(img.get_height()))
		for i in 32:
			var x := int(float(i) / 32.0 * float(img.get_width()))
			var c := img.get_pixel(x, y)
			h = (h ^ int(c.r * 255.0)) * 16777619
			h = (h ^ int(c.g * 255.0)) * 16777619
			h = (h ^ int(c.b * 255.0)) * 16777619
			h = (h ^ int(c.a * 255.0)) * 16777619
			h = h & 0x7FFFFFFF
	return h

func _test_scenes() -> void:
	_check(BackgroundThemes.scene_count() == 50, "scene_count_50")
	# Exactly 5 per chapter, base theme = chapter-1.
	for ch in 10:
		var count := 0
		for i in 50:
			if BackgroundThemes.scene_theme(i) == ch:
				count += 1
		_check(count == 5, "scene_chapter_%d_has_5" % ch)
	# Unique names + fingerprints.
	var names := {}
	var fps := {}
	for i in 50:
		_check(not names.has(BackgroundThemes.scene_name(i)),
			"scene_%d_name_unique" % i)
		names[BackgroundThemes.scene_name(i)] = i
		var fp := BackgroundThemes.scene_fingerprint(i)
		_check(fp != "", "scene_%d_fingerprint_nonempty" % i)
		_check(not fps.has(fp), "scene_%d_fingerprint_unique" % i)
		fps[fp] = i
		var layers: Array = BackgroundThemes.scene_layers(i)
		_check(layers.size() >= 1 and layers.size() <= 3,
			"scene_%d_layer_count_1_to_3" % i)
		var kinds := {}
		for spec in layers:
			_check(LANDMARK_KINDS.has(String(spec["kind"])),
				"scene_%d_overlay_is_landmark_kind" % i)
			_check(not kinds.has(String(spec["kind"])),
				"scene_%d_overlay_kinds_unique" % i)
			kinds[String(spec["kind"])] = true
			_check(float(spec["speed"]) >= 0.05 and float(spec["speed"]) <= 0.70,
				"scene_%d_speed_in_depth_band" % i)
			_check(float((spec["tint"] as Color).a) >= 0.25
				and float((spec["tint"] as Color).a) <= 0.60,
				"scene_%d_overlay_alpha_modest" % i)
	# Per-chapter: the 5 scenes have distinct landmark kind sets.
	for ch in 10:
		var sets := {}
		for s in 5:
			var i := ch * 5 + s
			var ks: Array = []
			for spec in BackgroundThemes.scene_layers(i):
				ks.append(String(spec["kind"]))
			ks.sort()
			var key := ";".join(PackedStringArray(ks))
			_check(not sets.has(key), "scene_chapter_%d_kind_set_unique" % ch)
			sets[key] = i
	# scene_of mapping.
	_check(BackgroundThemes.scene_of(1) == 0, "scene_of_1")
	_check(BackgroundThemes.scene_of(10) == 0, "scene_of_10")
	_check(BackgroundThemes.scene_of(11) == 1, "scene_of_11")
	_check(BackgroundThemes.scene_of(51) == 5, "scene_of_51")
	_check(BackgroundThemes.scene_of(500) == 49, "scene_of_500")
	# Overlay pixel hashes unique across all 50 scenes (first overlay).
	var dir_script := load("res://Scripts/BackgroundDirector.gd")
	var hashes := {}
	for i in 50:
		var spec: Dictionary = BackgroundThemes.scene_layers(i)[0]
		var tex: Texture2D = dir_script._build_texture(String(spec["kind"]),
			int(spec["seed"]))
		var h := _pixhash(tex.get_image())
		_check(not hashes.has(h), "scene_%d_overlay_pixhash_unique" % i)
		hashes[h] = i
	# Runtime: prewarm, then apply_scene for all 50 within budget, no stale layers.
	var dir: Node = dir_script.new()
	add_child(dir)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(dir.scene_count() == 50, "director_scene_count_50")
	var waited := 0
	while bool(dir.prewarm_pending()) and waited < 1200:
		await get_tree().process_frame
		waited += 1
	_check(not bool(dir.prewarm_pending()), "scene_prewarm_completes")
	var worst := 0.0
	var worst_scene := -1
	for i in 50:
		var t0 := Time.get_ticks_usec()
		dir.apply_scene(i)
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		if ms > worst:
			worst = ms
			worst_scene = i
		_check(dir.current_scene() == i, "apply_scene_%d_current" % i)
		var expected: Array = []
		for spec in BackgroundThemes.layers_of(BackgroundThemes.scene_theme(i)):
			expected.append(String(spec["kind"]))
		for spec in BackgroundThemes.scene_layers(i):
			expected.append(String(spec["kind"]))
		_check(dir.layer_kinds() == expected, "apply_scene_%d_layer_kinds" % i)
	print("apply_scene worst=%.2f ms scene=%d budget=25.0 ms" % [worst, worst_scene])
	_check(worst < 25.0, "apply_scene_under_budget")
	# Switching scene -> theme -> scene leaves no stale layers.
	dir.apply_scene(3)
	var scene_kinds: Array = dir.layer_kinds()
	dir.apply_theme(0)
	_check(dir.current_scene() == -1, "apply_theme_clears_scene")
	var theme_kinds: Array = []
	for spec in BackgroundThemes.layers_of(0):
		theme_kinds.append(String(spec["kind"]))
	_check(dir.layer_kinds() == theme_kinds, "apply_theme_no_stale_scene_layers")
	dir.apply_scene(3)
	_check(dir.layer_kinds() == scene_kinds, "apply_scene_restores_scene_layers")
	dir.queue_free()
	await get_tree().process_frame
