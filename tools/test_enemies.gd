extends Node
## Headless ENM gate (docs/design/enemies.md). Run:
##   godot --headless --path . res://tools/test_enemies.tscn
## Asserts: registry complete (24 ids, all scenes load), grunt speeds
## <= 5.0, boss pattern descriptors respect speed <= 9.0 and wall gaps
## >= 96, EnemyBullet despawn logic, and that 2-3 enemy scenes + a boss
## instantiate and step _physics_process headless without errors.

const BossBaseScript: Script = preload("res://Scripts/enemies/bosses/BossBase.gd")

var _failures: Array[String] = []

func _check(cond: bool, label: String) -> void:
	if not cond:
		_failures.append(label)
		print("FAIL: ", label)

func _ready() -> void:
	_test_registry()
	_test_grunt_speeds()
	_test_boss_patterns()
	_test_enemy_bullet()
	_test_enemy_art()
	_test_instantiate_step()
	if _failures.is_empty():
		print("RESULT=PASS")
		get_tree().quit(0)
	else:
		print("RESULT=FAIL failures=", _failures.size())
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)

func _test_registry() -> void:
	var ids := EnemyRegistry.id_list()
	_check(ids.size() == 24, "registry id_list size 24, got %d" % ids.size())
	for id in ids:
		_check(EnemyRegistry.has(id), "registry has(%s)" % id)
		_check(EnemyRegistry.scene_for(id) != null, "registry scene_for(%s) non-null" % id)
	_check(EnemyRegistry.is_boss("boss_hornet"), "is_boss(boss_hornet)")
	_check(not EnemyRegistry.is_boss("diver"), "not is_boss(diver)")
	_check(not EnemyRegistry.has("nope"), "has(nope) false")
	_check(EnemyRegistry.scene_for("nope") == null, "scene_for(nope) null")

func _scene_prop(state: SceneState, prop: StringName) -> Variant:
	for i in range(state.get_node_property_count(0)):
		if state.get_node_property_name(0, i) == prop:
			return state.get_node_property_value(0, i)
	return null

func _test_grunt_speeds() -> void:
	var grunts := ["simple", "weaver", "tank", "diver", "sniper", "kamikaze", "orbiter",
		"splitter", "bomber", "shielded", "turret", "carrier", "stealth", "lancer"]
	for id in grunts:
		var scene := EnemyRegistry.scene_for(id)
		_check(scene != null, "grunt scene %s" % id)
		if scene == null:
			continue
		var state := scene.get_state()
		var speed := float(_scene_prop(state, &"speed"))
		_check(speed <= 5.0, "grunt %s speed %.2f <= 5.0" % [id, speed])
		_check(speed > 0.0, "grunt %s speed > 0" % id)
	# Spot-check doc HP/points.
	var expect := {"diver": [2, 20], "sniper": [2, 40], "kamikaze": [1, 25],
		"orbiter": [2, 35], "splitter": [3, 20], "bomber": [4, 50],
		"shielded": [4, 60], "turret": [5, 45], "carrier": [6, 80],
		"stealth": [2, 55], "lancer": [2, 30]}
	for id in expect.keys():
		var state := EnemyRegistry.scene_for(id).get_state()
		_check(int(_scene_prop(state, &"hp")) == expect[id][0], "%s hp" % id)
		_check(int(_scene_prop(state, &"points")) == expect[id][1], "%s points" % id)

func _test_boss_patterns() -> void:
	# Descriptor builders: speed cap + wall gap.
	var fan: Array = BossBaseScript.fan_descriptors(5, 40.0, 4.0, 90.0, 5, Color.WHITE)
	_check(fan.size() == 5, "fan descriptor count 5")
	for d in fan:
		_check(float(d["speed"]) <= 9.0, "fan speed <= 9")
	var wall: Array = BossBaseScript.wall_descriptors(96.0, 24.0, 4.0, 360.0, 720.0, 5, Color.WHITE)
	for d in wall:
		_check(absf(float(d["x"]) - 360.0) > 48.0, "wall gap >= 96 respected")
		_check(float(d["speed"]) <= 9.0, "wall speed <= 9")
	var spiral: Array = BossBaseScript.spiral_descriptors(6, 3.0, 5.5, 90.0, 5, Color.WHITE)
	_check(spiral.size() == 6, "spiral arms 6")
	var burst: Array = BossBaseScript.aimed_burst_descriptors(3, 0.15, 5.5, 90.0, 5, Color.WHITE)
	_check(burst.size() == 3 and float(burst[2]["delay"]) == 0.3, "burst delays")
	# Every boss: phase_defs speeds <= 9, wall gaps >= 96, base HP > 0.
	for id in EnemyRegistry.id_list():
		if not EnemyRegistry.is_boss(id):
			continue
		var boss := EnemyRegistry.scene_for(id).instantiate()
		add_child(boss)
		boss.call("setup", Vector2(360, -100))
		_check(int(boss.get("base_hp")) > 0, "%s base_hp > 0" % id)
		for def in boss.call("phase_defs"):
			_check_pattern_def(def, id)
			if def.has("secondary"):
				_check_pattern_def(def["secondary"], id + " secondary")
			if def.has("tertiary"):
				_check_pattern_def(def["tertiary"], id + " tertiary")
		remove_child(boss)
		boss.queue_free()

func _check_pattern_def(def: Dictionary, label: String) -> void:
	if def.has("speed"):
		_check(float(def["speed"]) <= 9.0, "%s speed %.2f <= 9" % [label, float(def["speed"])])
	if def.has("gap"):
		_check(float(def["gap"]) >= 96.0, "%s gap %.1f >= 96" % [label, float(def["gap"])])
	if def.has("arms"):
		_check(int(def["arms"]) <= 6, "%s arms <= 6" % label)

func _test_enemy_bullet() -> void:
	var scene: PackedScene = load("res://Scenes/enemies/enemy_bullet.tscn")
	var bullet := scene.instantiate()
	add_child(bullet)
	bullet.call("setup", Vector2(360, 640), 90.0, 5.0, 5, Color(1, 0.4, 0.4))
	var y0: float = bullet.position.y
	bullet.call("_physics_process", 1.0 / 60.0)
	_check(bullet.position.y > y0, "enemy_bullet moves down at speed 5")
	# Off-screen despawn.
	bullet.position = Vector2(360, 1280 + 41.0)
	bullet.call("_physics_process", 1.0 / 60.0)
	_check(bullet.is_queued_for_deletion(), "enemy_bullet despawns off-screen")
	var bullet2 := scene.instantiate()
	add_child(bullet2)
	bullet2.call("setup", Vector2(360, 640), 90.0, 5.0, 5, Color.WHITE)
	bullet2.set("_age", 7.99)
	bullet2.call("_physics_process", 1.0 / 60.0)
	_check(bullet2.is_queued_for_deletion(), "enemy_bullet despawns after 8s")

func _tex_hash(tex: ImageTexture) -> int:
	var img := tex.get_image()
	var h := 2166136261
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var c := img.get_pixel(x, y)
			h = (h * 31 + int(c.r * 255.0)) & 0x7fffffff
			h = (h * 31 + int(c.g * 255.0)) & 0x7fffffff
			h = (h * 31 + int(c.b * 255.0)) & 0x7fffffff
			h = (h * 31 + int(c.a * 255.0)) & 0x7fffffff
	return h

func _test_enemy_art() -> void:
	var grunts := ["simple", "weaver", "tank", "diver", "sniper", "kamikaze", "orbiter",
		"splitter", "splitter_shard", "bomber", "mine", "shielded", "turret", "carrier",
		"stealth", "lancer"]
	for kind in grunts:
		var tex := EnemyArt.make_texture(kind, 0)
		_check(tex != null, "art grunt %s non-null" % kind)
		if tex == null:
			continue
		var img := tex.get_image()
		_check(img.get_width() == 64 and img.get_height() == 64,
			"art grunt %s size 64x64 got %dx%d" % [kind, img.get_width(), img.get_height()])
		_check(EnemyArt.make_texture(kind, 0) == tex, "art grunt %s cached instance" % kind)
		_check(_tex_hash(EnemyArt.make_texture(kind, 1)) != _tex_hash(tex),
			"art grunt %s skin 1 differs from legacy" % kind)
		_check(_tex_hash(EnemyArt.make_texture(kind, 10)) != _tex_hash(tex),
			"art grunt %s skin 10 differs from legacy" % kind)
		_check(_tex_hash(EnemyArt.make_texture(kind, 0, true)) != _tex_hash(tex),
			"art grunt %s elite differs" % kind)
		_check(EnemyArt.make_elite_texture(kind, 0) == EnemyArt.make_texture(kind, 0, true),
			"art grunt %s elite helper cached" % kind)
	# All 11 skins pairwise distinct for a sample grunt and a sample boss.
	var seen := {}
	for s in range(11):
		var h := _tex_hash(EnemyArt.make_texture("diver", s))
		_check(not seen.has(h), "art diver skin %d hash unique" % s)
		seen[h] = true
	var bosses := ["boss_hornet", "boss_warden", "boss_goliath", "boss_tempest", "boss_tyrant",
		"boss_frost", "boss_magma", "boss_leviathan", "boss_neon", "boss_hivemind"]
	for kind in bosses:
		var tex := EnemyArt.make_boss_texture(kind, Color(1.0, 0.8, 0.2), 0)
		_check(tex != null, "art boss %s non-null" % kind)
		if tex == null:
			continue
		var img := tex.get_image()
		_check(img.get_width() == 128 and img.get_height() == 128,
			"art boss %s size 128x128 got %dx%d" % [kind, img.get_width(), img.get_height()])
		_check(EnemyArt.make_boss_texture(kind, Color(1.0, 0.8, 0.2), 0) == tex,
			"art boss %s cached instance" % kind)
		_check(_tex_hash(EnemyArt.make_boss_texture(kind, Color(1.0, 0.8, 0.2), 1)) != _tex_hash(tex),
			"art boss %s skin 1 differs" % kind)
		_check(_tex_hash(EnemyArt.make_boss_texture(kind, Color(1.0, 0.8, 0.2), 0, true)) != _tex_hash(tex),
			"art boss %s elite differs" % kind)
		_check(_tex_hash(EnemyArt.make_boss_texture(kind, Color(0.2, 0.8, 1.0), 0)) != _tex_hash(tex),
			"art boss %s accent differs" % kind)
	seen.clear()
	for s in range(11):
		var h := _tex_hash(EnemyArt.make_boss_texture("boss_hornet", Color(1.0, 0.8, 0.2), s))
		_check(not seen.has(h), "art boss_hornet skin %d hash unique" % s)
		seen[h] = true
	# set_chapter clamping + default-skin resolution.
	EnemyArt.set_chapter(0)
	_check(EnemyArt.active_skin == 0, "set_chapter(0) -> 0")
	EnemyArt.set_chapter(5)
	_check(EnemyArt.active_skin == 5, "set_chapter(5) -> 5")
	_check(EnemyArt.make_texture("diver") == EnemyArt.make_texture("diver", 5),
		"default skin resolves to active_skin")
	_check(_tex_hash(EnemyArt.make_texture("diver")) != _tex_hash(EnemyArt.make_texture("diver", 0)),
		"active skin 5 differs from legacy")
	EnemyArt.set_chapter(99)
	_check(EnemyArt.active_skin == 10, "set_chapter(99) clamps to 10")
	EnemyArt.set_chapter(-3)
	_check(EnemyArt.active_skin == 0, "set_chapter(-3) clamps to 0")
	EnemyArt.set_chapter(0)
	# Bullets: non-null, 16x16, cached, color-sensitive.
	var b1 := EnemyArt.make_bullet_texture(Color(1.0, 0.4, 0.4))
	_check(b1 != null, "bullet texture non-null")
	if b1 != null:
		var bimg := b1.get_image()
		_check(bimg.get_width() == 16 and bimg.get_height() == 16, "bullet size 16x16")
		_check(EnemyArt.make_bullet_texture(Color(1.0, 0.4, 0.4)) == b1, "bullet cached instance")
		_check(_tex_hash(EnemyArt.make_bullet_texture(Color(0.4, 0.4, 1.0))) != _tex_hash(b1),
			"bullet color differs")

func _test_instantiate_step() -> void:
	for id in ["diver", "kamikaze", "sniper"]:
		var enemy := EnemyRegistry.scene_for(id).instantiate()
		add_child(enemy)
		enemy.call("setup", Vector2(360, 100))
		for i in range(5):
			enemy.call("_physics_process", 1.0 / 60.0)
		_check(is_instance_valid(enemy), "%s steps 5 frames" % id)
		remove_child(enemy)
		enemy.queue_free()
	var boss := EnemyRegistry.scene_for("boss_hornet").instantiate()
	add_child(boss)
	boss.call("setup", Vector2(360, -100))
	for i in range(10):
		boss.call("_physics_process", 1.0 / 60.0)
	_check(boss.position.y > -100.0, "boss entrance moves down")
	_check(int(boss.get("_phase")) == 0, "boss starts phase 0")
	remove_child(boss)
	boss.queue_free()
