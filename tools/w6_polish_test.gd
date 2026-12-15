extends Node
## W6 polish structural gate for 008-shmup (test-first, headless).
##
## Structural assertions only -- no pixel checks:
##  * SCRIPT_PARSE gate: every .gd under res://Scripts and res://Scenes loads
##    and can_instantiate() (W2 lesson: CanvasLayer must not use Control-scope
##    constants -> that shows up here as a parse error).
##  * Background: >= 4 themes, >= 3 layers each, layer-KIND fingerprints must
##    differ between themes (structural variety, not hue shifts).
##  * Pools: prewarm, reuse counters, zero allocation in steady state.
##  * FX particle budget and screen-shake budget are hard-capped.
##  * Waves: distinct themes + distinct enemy mixes, no difficulty spike
##    (spawn interval >= baseline 1.0 s, enemy speed <= baseline 5.0).
##  * HUD / game-over / menu polish nodes exist and update.
##
## Run: godot --headless --path . res://tools/w6_polish_test.tscn --fixed-fps 60
## Exit code 0 = PASS. Prints one W6CHK line per check + a W6_RESULT verdict.

const SCRIPT_DIRS := ["res://Scripts", "res://Scenes"]
const BASELINE_ENEMY_SPEED := 5.0
const BASELINE_SPAWN_INTERVAL := 1.0
const BASELINE_METEOR_CAP := 50
const WARMUP_FRAMES := 600
const MEASURE_FRAMES := 300

var _checks := 0
var _fails := 0
var _failed_names: Array[String] = []
var _main: Node = null
var _pools: Node = null
var _bg: Node = null
var _watchdog := 0
var _finished := false
var _load_ms := 0.0

func _ready() -> void:
	print("W6_TEST_START")
	_run.call_deferred()

func _process(_delta: float) -> void:
	if _finished:
		return
	_watchdog += 1
	if _watchdog > 2400:
		_check(false, "watchdog", "test did not finish in 2400 process frames")
		_finish()

func _check(ok: bool, check_name: String, detail: String = "") -> void:
	_checks += 1
	var tag := "PASS"
	if not ok:
		_fails += 1
		_failed_names.append(check_name)
		tag = "FAIL"
	print("W6CHK %s %s %s" % [tag, check_name, detail])

func _frames(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame

# ---------------------------------------------------------------- entry point

func _run() -> void:
	_check_parse_gate()
	await _boot_main()
	if _main == null:
		_finish()
		return
	_check_pools_registered()
	await _check_pool_steady_state()
	_check_fx_budget()
	_check_background_themes()
	_check_waves()
	_check_enemy_variety()
	_check_hud()
	_check_screen_shake()
	_check_difficulty_guard()
	_check_game_over_polish()
	_check_menu_polish()
	_check_scene_shape()
	await _check_pool_restart_integrity()
	_finish()

# ------------------------------------------------------------------- helpers

func _collect_scripts(path: String, out: Array[String]) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		if not f.begins_with("."):
			var p := path.path_join(f)
			if d.current_is_dir():
				_collect_scripts(p, out)
			elif f.ends_with(".gd"):
				out.append(p)
		f = d.get_next()
	d.list_dir_end()

func _scene_node_names(path: String) -> Array[String]:
	var out: Array[String] = []
	var ps: PackedScene = load(path)
	if ps == null:
		return out
	var st := ps.get_state()
	for i in st.get_node_count():
		out.append(String(st.get_node_name(i)))
	return out

## Effective root property of a packed scene. Instantiate-and-read rather than
## SceneState::get_node_property: inherited scenes only store *overridden*
## properties in their own state, so a scene that keeps a script default would
## otherwise read as missing.
func _scene_root_prop(path: String, prop: String) -> Variant:
	var ps: PackedScene = load(path)
	if ps == null:
		return null
	var inst := ps.instantiate()
	if inst == null:
		return null
	var value: Variant = inst.get(prop)
	inst.free()
	return value

# ------------------------------------------------------------- 1. parse gate

func _check_parse_gate() -> void:
	var files: Array[String] = []
	for d in SCRIPT_DIRS:
		_collect_scripts(d, files)
	files.sort()
	var bad: Array[String] = []
	var stale: Array[String] = []
	for f in files:
		var res: Resource = load(f)
		if res == null or not (res is Script) or not (res as Script).can_instantiate():
			bad.append(f)
			continue
		# load() returns a usable GDScript resource even when the *body* failed
		# to compile (the node then silently degrades to its base type), so a
		# load()/can_instantiate() pair cannot see parse errors. reload()
		# re-parses and returns the real compiler status -- this is what catches
		# a stale global class cache or a CanvasLayer/Control constant mistake.
		var err := (res as GDScript).reload()
		# ERR_ALREADY_IN_USE is a *pass* by construction: instances exist, so the
		# script must have compiled (a parse error can never be instantiated).
		if err != OK and err != ERR_ALREADY_IN_USE:
			stale.append("%s(%s)" % [f, error_string(err)])
	_check(files.size() >= 15, "parse_gate_scripts_found", "count=%d" % files.size())
	_check(bad.is_empty(), "parse_gate_all_instantiable",
		"files=%d bad=[%s]" % [files.size(), ", ".join(bad)])
	_check(stale.is_empty(), "parse_gate_compiles_clean",
		"files=%d errors=[%s]" % [files.size(), ", ".join(stale)])

# ----------------------------------------------------------------- 2. boot up

func _boot_main() -> void:
	var t0 := Time.get_ticks_usec()
	var ps: PackedScene = load("res://Scenes/main.tscn")
	if ps == null:
		_check(false, "main_scene_loads", "load() returned null")
		return
	_main = ps.instantiate()
	add_child(_main)
	_load_ms = (Time.get_ticks_usec() - t0) / 1000.0
	await _frames(3)
	_check(true, "main_scene_boots", "load_ms=%.1f" % _load_ms)
	_pools = _main.get_node_or_null("pools")
	_bg = _main.get_node_or_null("background")

func _require(node: Node, name: String) -> bool:
	var found := node.get_node_or_null(name)
	_check(found != null, "node_present", name)
	return found != null

# -------------------------------------------------------------------- 3. pool

func _check_pools_registered() -> void:
	if _pools == null:
		_check(false, "pool_manager_present", "main/pools missing")
		return
	_check(true, "pool_manager_present", String(_pools.get_script().resource_path))
	_check(_pools.is_in_group("pool_manager"), "pool_manager_in_group")
	for key in ["bullet", "enemy_simple", "meteor_big", "meteor_medium",
			"meteor_small", "pickup_health", "pickup_energy", "explosion",
			"info_text", "muzzle_flash", "spark"]:
		_check(_pools.pool_for(key) != null, "pool_registered", key)

func _check_pool_steady_state() -> void:
	if _pools == null:
		_check(false, "pool_steady_state", "no pool manager")
		return
	# Warm up: let the player fly/shoot and meteors+enemies cycle so the pools
	# reach their working set before allocation is measured.
	await _frames(WARMUP_FRAMES)
	var created0: int = _pools.total_created()
	var reused0: int = _pools.total_reused()
	_pools.reset_alloc_peak()
	await _frames(MEASURE_FRAMES)
	var created1: int = _pools.total_created()
	var reused1: int = _pools.total_reused()
	var peak: int = _pools.alloc_peak()
	_check(created0 > 0, "pool_prewarm_created", "created_after_warmup=%d" % created0)
	_check(created1 == created0, "pool_zero_alloc_steady_state",
		"new_instantiates=%d (created %d -> %d)" % [created1 - created0, created0, created1])
	_check(peak == 0, "pool_alloc_peak_zero", "max_instantiates_in_one_frame=%d" % peak)
	_check(reused1 > reused0, "pool_reuse_active",
		"reused %d -> %d (+%d)" % [reused0, reused1, reused1 - reused0])
	_check(_pools.total_denials() >= 0, "pool_counters_readable",
		"created=%d reused=%d denials=%d" % [created1, reused1, _pools.total_denials()])

func _check_fx_budget() -> void:
	if _pools == null:
		_check(false, "fx_budget", "no pool manager")
		return
	var spawned: Array = []
	for i in 40:
		var n: Node = _pools.acquire("explosion")
		if n != null:
			spawned.append(n)
	var live_fx: int = _pools.fx_live
	var budget: int = int(_pools.fx_particle_budget)
	_check(budget > 0, "fx_budget_configured", "budget=%d live=%d" % [budget, live_fx])
	_check(live_fx <= budget, "fx_budget_respected", "live=%d budget=%d" % [live_fx, budget])
	_check(int(_pools.pool_for("explosion").denials) > 0, "fx_overflow_denied",
		"requested=40 spawned=%d denials=%d" % [spawned.size(), _pools.pool_for("explosion").denials])
	for n in spawned:
		_pools.release_node(n)
	_check(int(_pools.fx_live) <= budget, "fx_budget_after_release",
		"live=%d budget=%d" % [_pools.fx_live, budget])

# -------------------------------------------------------------- 4. background

## A restart must not shuffle instances between pools: every pool has to give
## back the node type it was configured with. Regression guard -- an earlier
## release_all() released *every* managed node into whichever pool asked, so
## after the first death Player.shoot() was handed Explosion nodes.
func _check_pool_restart_integrity() -> void:
	var expect := {
		"bullet": "Bullet.gd",
		"enemy_simple": "Enemy.gd",
		"meteor_big": "Meteor.gd",
		"explosion": "Explosion.gd",
		"muzzle_flash": "MuzzleFlash.gd",
		"info_text": "InfoText.gd",
	}
	_pools.call("restart")
	await _frames(3)
	var bad := ""
	for key in expect:
		var node: Node = _pools.call("acquire", String(key))
		if node == null:
			bad += "%s=null " % String(key)
			continue
		var scr := node.get_script() as Script
		var fname := "<?> " if scr == null else String(scr.resource_path.get_file())
		if fname != String(expect[key]):
			bad += "%s->%s " % [String(key), fname]
		_pools.call("release_node", node)
	_check(bad == "", "pool_restart_type_integrity",
		("mismatched pools: " + bad) if bad != "" else "every pool returned its own type")


func _check_background_themes() -> void:
	if _bg == null:
		_check(false, "background_director_present", "main/background missing")
		return
	_check(true, "background_director_present",
		String(_bg.get_script().resource_path))
	var n: int = int(_bg.theme_count())
	_check(n >= 4, "background_theme_count", "themes=%d" % n)
	var seen := {}
	var all_kinds := {}
	for i in n:
		_bg.apply_theme(i)
		var kinds: Array = _bg.layer_kinds()
		var speeds: Array = _bg.layer_speeds()
		_check(kinds.size() >= 3, "bg_layer_count",
			"theme=%d(%s) layers=%d" % [i, String(_bg.theme_name(i)), kinds.size()])
		var distinct := {}
		for k in kinds:
			distinct[String(k)] = true
			all_kinds[String(k)] = true
		_check(distinct.size() == kinds.size(), "bg_layer_kinds_unique_within_theme",
			"theme=%d kinds=%s" % [i, ",".join(PackedStringArray(kinds))])
		var uniq_speeds := {}
		for s in speeds:
			uniq_speeds[str(int(float(s) * 1000.0))] = true
		_check(uniq_speeds.size() == speeds.size(), "bg_layer_speeds_distinct",
			"theme=%d speeds=%s" % [i, str(speeds)])
		var fp := String(_bg.fingerprint())
		_check(not seen.has(fp), "bg_fingerprint_unique",
			"theme=%d fp=%s seen_by=%s" % [i, fp, str(seen.get(fp, "-"))])
		seen[fp] = i
	_check(all_kinds.size() >= 4, "bg_kind_catalog_variety",
		"kinds_used=%d [%s]" % [all_kinds.size(), ",".join(PackedStringArray(all_kinds.keys()))])
	# Structural (not hue) variety: at least one non-starfield kind must exist.
	var non_star := 0
	for k in all_kinds.keys():
		if not String(k).begins_with("star"):
			non_star += 1
	_check(non_star >= 2, "bg_non_starfield_layers", "non_star_kinds=%d" % non_star)
	_bg.apply_theme(0)

# -------------------------------------------------------------------- 5. waves

func _check_waves() -> void:
	var wd := _main.get_node_or_null("wave_director")
	if wd == null:
		_check(false, "wave_director_present", "main/wave_director missing")
		return
	_check(true, "wave_director_present", String(wd.get_script().resource_path))
	if not wd.has_method("wave_defs"):
		_check(false, "wave_defs_api", "wave_director.wave_defs() missing")
		return
	var waves: Array = wd.wave_defs()
	_check(waves.size() >= 4, "wave_count", "waves=%d" % waves.size())
	var themes := {}
	var mixes := {}
	var min_interval: float = 1.0e9
	for i in waves.size():
		var w: Dictionary = waves[i]
		themes[int(w.get("theme", -1))] = true
		var mix: Dictionary = w.get("mix", {})
		var keys: Array[String] = []
		for k in mix.keys():
			keys.append(String(k))
		keys.sort()
		mixes[";".join(keys)] = true
		min_interval = minf(min_interval, float(w.get("spawn_interval", 0.0)))
		_check(not mix.is_empty(), "wave_has_enemy_mix",
			"wave=%d(%s) mix=%s" % [i, String(w.get("name", "?")), str(mix)])
	_check(themes.size() >= 3, "wave_theme_variety", "distinct_themes=%d" % themes.size())
	_check(mixes.size() >= 3, "wave_enemy_mix_variety", "distinct_mixes=%d" % mixes.size())
	_check(min_interval >= BASELINE_SPAWN_INTERVAL - 0.001, "wave_spawn_interval_floor",
		"min_interval=%.2f baseline=%.2f" % [min_interval, BASELINE_SPAWN_INTERVAL])
	# Runtime: switching waves must actually change the backdrop fingerprint.
	if _bg != null and waves.size() >= 2:
		wd.goto_wave(0)
		var fp0 := String(_bg.fingerprint())
		wd.goto_wave(1)
		var fp1 := String(_bg.fingerprint())
		_check(fp0 != fp1, "wave_changes_backdrop", "w0=%s w1=%s" % [fp0, fp1])
		wd.goto_wave(0)

func _check_enemy_variety() -> void:
	var em := _main.get_node_or_null("enemy_manager")
	if em == null:
		_check(false, "enemy_manager_present", "main/enemy_manager missing")
		return
	var scenes: Array = em.enemy_scene_list()
	_check(scenes.size() >= 3, "enemy_scene_variety", "scenes=%d" % scenes.size())
	var patterns := {}
	for sc in scenes:
		var p := String(_scene_root_prop(String(sc.resource_path), "move_pattern"))
		if p == "" or p == "<null>":
			p = "straight"
		patterns[p] = true
	_check(patterns.size() >= 3, "enemy_move_pattern_variety",
		"patterns=[%s]" % ",".join(PackedStringArray(patterns.keys())))

# ---------------------------------------------------------------------- 6. HUD

func _check_hud() -> void:
	var hud := _main.get_node_or_null("hud")
	if hud == null:
		_check(false, "hud_present", "main/hud missing")
		return
	for child_name in ["health", "energy", "score", "wave_banner",
			"health_label", "energy_label"]:
		_check(hud.find_child(child_name, true, false) != null, "hud_node_present", child_name)
	_check(hud.has_method("show_wave"), "hud_method_show_wave")
	_check(hud.has_method("pop_score"), "hud_method_pop_score")
	if hud.has_method("show_wave"):
		hud.show_wave("Stone Rain")
		var banner = hud.find_child("wave_banner", true, false)
		_check(banner != null and String(banner.text).contains("Stone Rain"),
			"hud_wave_banner_text", "text=%s" % ("" if banner == null else String(banner.text)))
	if hud.has_method("pop_score"):
		hud.pop_score(25)
		_check(int(hud.score_popup_pool_size()) >= 4, "hud_score_popup_pool",
			"pool=%d" % int(hud.score_popup_pool_size()))
	hud.set_health(20)
	var bar = hud.find_child("health", true, false)
	var lbl = hud.find_child("health_label", true, false)
	_check(bar != null and int(bar.value) == 20, "hud_health_bar_value",
		"value=%s" % ("-" if bar == null else str(bar.value)))
	_check(lbl != null and String(lbl.text).contains("20"), "hud_health_label_value",
		"text=%s" % ("" if lbl == null else String(lbl.text)))
	hud.set_energy(55)
	var elbl = hud.find_child("energy_label", true, false)
	_check(elbl != null and String(elbl.text).contains("55"), "hud_energy_label_value",
		"text=%s" % ("" if elbl == null else String(elbl.text)))

# --------------------------------------------------------------- 7. screen shake

func _check_screen_shake() -> void:
	var cam := _main.get_node_or_null("player/cam")
	if cam == null:
		_check(false, "camera_present", "player/cam missing")
		return
	var shake := cam.get_node_or_null("shake")
	if shake == null:
		_check(false, "screen_shake_present", "player/cam/shake missing")
		return
	var cap: float = float(shake.max_offset)
	_check(cap > 0.0, "screen_shake_budget_configured", "max_offset=%.2f" % cap)
	for i in 20:
		shake.request(500.0)
	_check(float(shake.magnitude()) <= cap + 0.001, "screen_shake_budget_respected",
		"mag=%.2f cap=%.2f" % [float(shake.magnitude()), cap])

# ---------------------------------------------------------- 8. difficulty guard

func _check_difficulty_guard() -> void:
	var player := _main.get_node_or_null("player")
	if player != null:
		_check(float(player.speed) >= 4.5 - 0.001, "player_speed_not_nerfed",
			"speed=%s" % str(player.speed))
		_check(float(player.fire_interval) >= 0.2 - 0.001, "fire_interval_floor",
			"fire_interval=%s" % str(player.fire_interval))
	var em := _main.get_node_or_null("enemy_manager")
	if em != null:
		for sc in em.enemy_scene_list():
			var sp: float = float(_scene_root_prop(String(sc.resource_path), "speed"))
			_check(sp <= BASELINE_ENEMY_SPEED + 0.001, "enemy_speed_cap",
				"scene=%s speed=%.2f baseline=%.2f"
				% [String(sc.resource_path), sp, BASELINE_ENEMY_SPEED])
			_check(sp > 0.0, "enemy_speed_positive",
				"scene=%s speed=%.2f" % [String(sc.resource_path), sp])
	var mm := _main.get_node_or_null("meteor_manager")
	if mm != null:
		_check(int(mm.max_meteors) <= BASELINE_METEOR_CAP, "meteor_cap_floor",
			"max_meteors=%d baseline=%d" % [int(mm.max_meteors), BASELINE_METEOR_CAP])
	var wd := _main.get_node_or_null("wave_director")
	if wd != null:
		var waves: Array = wd.wave_defs()
		for w in waves:
			_check(float(w.get("meteor_cap", 0)) <= BASELINE_METEOR_CAP,
				"wave_meteor_cap", "cap=%s" % str(w.get("meteor_cap", 0)))

# ------------------------------------------------------------- 9. game over/menu

func _check_game_over_polish() -> void:
	var go = load("res://Scenes/gui/game_over.tscn").instantiate()
	add_child(go)
	go.setup(4321, "Stone Rain")
	var score_lbl = go.find_child("score", true, false)
	var wave_lbl = go.find_child("wave", true, false)
	var best_lbl = go.find_child("best", true, false)
	_check(score_lbl != null and String(score_lbl.text).contains("4321"),
		"gameover_score_label", "text=%s" % ("" if score_lbl == null else String(score_lbl.text)))
	_check(wave_lbl != null and String(wave_lbl.text).contains("Stone Rain"),
		"gameover_wave_label", "text=%s" % ("" if wave_lbl == null else String(wave_lbl.text)))
	_check(best_lbl != null and String(best_lbl.text).length() > 0,
		"gameover_best_label", "text=%s" % ("" if best_lbl == null else String(best_lbl.text)))
	go.free()

func _check_menu_polish() -> void:
	# main_menu.tscn auto-plays into the game under headless, so inspect the
	# packed state instead of instantiating it.
	var names := _scene_node_names("res://Scenes/gui/main_menu.tscn")
	_check(names.has("best_score"), "menu_best_score_node", "names=%d" % names.size())
	_check(names.has("background"), "menu_background_node", "names=%d" % names.size())
	_check(names.has("howto"), "menu_howto_node", "names=%d" % names.size())

# -------------------------------------------------------------- 10. scene shape

func _check_scene_shape() -> void:
	var particles := 0
	var lights := 0
	var sprites := 0
	var stack: Array = [_main]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			if c is GPUParticles2D or c is CPUParticles2D:
				particles += 1
			elif c is PointLight2D:
				lights += 1
			elif c is Sprite2D:
				sprites += 1
			stack.append(c)
	print("W6_METRICS nodes=%d sprites=%d particles=%d lights=%d load_ms=%.1f" % [
		count_nodes(_main), sprites, particles, lights, _load_ms])
	_check(particles >= 3, "particle_fx_present", "particle_nodes=%d" % particles)
	_check(_bg != null and _bg.get_child_count() >= 3, "background_layers_in_tree",
		"layers=%d" % (0 if _bg == null else _bg.get_child_count()))

func count_nodes(root: Node) -> int:
	var total := 0
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		total += 1
		for c in n.get_children():
			stack.append(c)
	return total

# ------------------------------------------------------------------- teardown

func _finish() -> void:
	if _finished:
		return
	_finished = true
	var verdict := "PASS" if _fails == 0 else "FAIL"
	if _fails > 0:
		print("W6_FAILED " + ", ".join(_failed_names))
	print("W6_RESULT checks=%d pass=%d fail=%d verdict=%s"
		% [_checks, _checks - _fails, _fails, verdict])
	print("W6_TEST_END")
	_teardown_and_quit.call_deferred()

## Free the booted scene before quitting: the leak report at exit is a signal
## this harness cares about, and quit() never runs deferred frees.
func _teardown_and_quit() -> void:
	if is_instance_valid(_main):
		_main.free()
	get_tree().quit(0 if _fails == 0 else 1)
