extends Node
## Headless VFX2 gate: 10 themes, unique kind fingerprints, new director
## kinds, BombBlast / BossDefeatFx instantiate + setup + auto-despawn.
## Run: godot --headless --path . res://tools/test_vfx2.tscn

const EXPECTED_NAMES := ["Deep Field", "Outer Rim", "Dust Belt", "Storm Front",
	"Giant's Court", "Ice Rift", "Lava Foundry", "Bubble Abyss", "Neon City",
	"Solar Hive"]
const NEW_KINDS := ["ice_cracks", "lava_flow", "bubble_columns", "city_grid",
	"solar_flare"]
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
	_check(catalog.size() == 11, "kind_catalog_11")
	for k in NEW_KINDS:
		_check(catalog.has(k), "kind_catalog_has_" + k)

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
