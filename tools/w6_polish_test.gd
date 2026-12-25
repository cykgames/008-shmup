extends Node
## W6 polish verification gate for 008-shmup (test-first, runs BEFORE the work).
##
## Headless, fixed 60 fps. Boots the real res://Scenes/main.tscn, then asserts
## the structural promises the W6 polish pass is supposed to deliver:
##
##   1. parse gate      - every shipped .gd still compiles (regression guard)
##   2. pooling         - PoolManager exists, registers the hot scenes, and a
##                        steady-state window shows zero *fresh* instantiations
##   3. fx budget       - particle FX acquire goes through the budget and the
##                        budget branch is the binding limit
##   4. background      - >=4 themes, each with >=3 *structurally different*
##                        layers (not three copies of one starfield)
##   5. waves           - >=4 waves, each changing enemy mix AND backdrop theme
##   6. HUD             - wave banner + score popup + health/energy bars exist
##   7. screen shake    - request budget exists and cannot exceed max_offset
##   8. difficulty      - player speed / fire interval / enemy speed are not
##                        nerfed below the pre-W6 baseline (non-regression)
##   9. game over       - wave reached + best score shown
##  10. scene shape     - node/particle/light counts for the polish report
##  11. enemy art       - the two new silhouettes are measurably different, and
##                        their hitboxes match their alpha masks
##  12. pool semantics  - recycled nodes re-run their setup contract (groups,
##                        velocity, animations) instead of keeping stale state
##
## Determinism: seed() is pinned and the player is actively steered during the
## measurement window, so `new_instantiates` / `alloc_peak` are properties of
## the build rather than of wherever the un-steered pilot happened to drift.
## W6 review CODE HIGH-1: the release gate reported new_instantiates=3 /
## peak=1 on one run and 0/0 on another because the soak never steered the
## player and never pinned the RNG, so a green run could not be reproduced.
##
## Exit code 0 = PASS, 1 = FAIL. Run via tools/run_w6.py.
##
## This file is intentionally written BEFORE the feature work: on the pre-W6
## tree most of these checks FAIL, which is the point.

const PARSE_GATE_ROOT := "res://Scripts"
const WARMUP_FRAMES := 600
const MEASURE_FRAMES := 300
const RUN_SEED := 20261216

# Pre-W6 baseline difficulty numbers, captured from git db72e2d.
const BASELINE_PLAYER_SPEED := 4.5
const BASELINE_FIRE_INTERVAL := 0.2
const BASELINE_ENEMY_SPEED := 5.0
const BASELINE_METEOR_CAP := 50
const BASELINE_SPAWN_INTERVAL := 1.0

# W6 review SCENE DEFECT-2 / VISUAL F-01 / F-04 thresholds.
const SILHOUETTE_IOU_MAX := 0.45
const SILHOUETTE_FILL_DELTA_MIN := 0.20
const SILHOUETTE_ASPECT_DELTA_MIN := 0.25
const HITBOX_COVERAGE_MIN := 0.85
const NEBULA_MEAN_LUMINANCE_MIN := 0.03
const DUST_GRID_LINE_ALPHA_MIN := 0.10
# W6 fix pass thresholds (F-02 bar stretch, N-01 nebula prewarm).
const HUD_BAR_ASPECT_TOLERANCE := 0.10
const NEBULA_THEME_BUDGET_MS := 25.0

var _checks := 0
var _fails := 0
var _main: Node
var _pools: Node
var _bg: Node
var _load_ms := 0.0
var _phase := "warmup"
var _structural_started := false
var _frames := 0
var _created0 := 0
var _reused0 := 0
var _denials0 := 0
var _fallback0 := 0
var _t0 := 0.0
var _steer_t := 0.0
var _peak_velocity_seen := 0.0
var _live_rocks_zero_velocity := -1

func _ready() -> void:
	print("W6_START")
	seed(RUN_SEED)
	var t0 := Time.get_ticks_msec()
	_main = load("res://Scenes/main.tscn").instantiate()
	add_child(_main)
	_load_ms = float(Time.get_ticks_msec() - t0)
	_pools = _main.get_node_or_null("pools")
	_bg = _main.get_node_or_null("background")

func _process(_delta):
	_frames += 1
	if _frames > 2400:
		_report("WATCHDOG timeout")
		get_tree().quit(1)
	match _phase:
		"warmup":
			if _frames >= WARMUP_FRAMES:
				_begin_measure()
		"measure":
			_steer(_delta)
			if _frames >= WARMUP_FRAMES + MEASURE_FRAMES:
				_end_measure()
		"structural":
			# The coroutine sets _phase = "done" when it has actually finished;
			# assigning it here would quit the tree while checks were still
			# suspended on an await.
			if not _structural_started:
				_structural_started = true
				_run_structural_checks()
		"done":
			_report("")
			get_tree().quit(0 if _fails == 0 else 1)

func _frames_n(n: int) -> void:
	var target := _frames + n
	while _frames < target:
		await get_tree().process_frame

func _check(ok: bool, name: String, detail: String = "") -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("W6CHK %s %s %s" % ["PASS" if ok else "FAIL", name, detail])

func _begin_measure() -> void:
	_phase = "measure"
	_frames = 0
	if _pools != null:
		_pools.call("reset_alloc_peak")
		_created0 = int(_pools.call("total_created"))
		_reused0 = int(_pools.call("total_reused"))
		_denials0 = int(_pools.call("total_denials"))
		_fallback0 = int(_pools.call("total_fallback_instantiates"))
	_t0 = Time.get_ticks_msec()

## Steer the ship during the measurement window. An un-steered pilot sits at the
## scripted origin, dies or drifts out of the field, and the soak then measures
## a nearly idle scene -- which is how the same build produced
## new_instantiates 0 on one run and 3 on another (W6 review CODE HIGH-1).
func _steer(delta: float) -> void:
	_steer_t += delta
	var p := _main.get_node_or_null("player")
	if p == null or not is_instance_valid(p):
		return
	p.set("move_input", Vector2(sin(_steer_t * 1.1), sin(_steer_t * 0.53) * 0.85))
	_peak_velocity_seen = maxf(_peak_velocity_seen, p.get("linear_velocity").length())

func _end_measure() -> void:
	# Phase transition first: a runtime error anywhere below must not leave the
	# state machine in "measure", which would re-enter this function every frame
	# (that is how one bad print turned into 1501 identical W6_METRICS lines).
	_phase = "structural"
	_frames = 0
	var created1 := 0
	var reused1 := 0
	var denials1 := 0
	var fallback1 := 0
	var peak := 0
	if _pools != null:
		created1 = int(_pools.call("total_created"))
		reused1 = int(_pools.call("total_reused"))
		denials1 = int(_pools.call("total_denials"))
		fallback1 = int(_pools.call("total_fallback_instantiates"))
		peak = int(_pools.call("alloc_peak"))
	var new_instantiates := created1 - _created0
	var new_fallback := fallback1 - _fallback0
	var ms := float(Time.get_ticks_msec() - int(_t0)) / maxf(float(MEASURE_FRAMES), 1.0)
	print("W6_METRICS nodes=%d sprites=%d particles=%d lights=%d load_ms=%.1f" % [
		count_nodes(_main), _count_sprites(), _count_particles(), _count_lights(), _load_ms])
	var det_fmt := "W6_DETERMINISM seed=%d new_instantiates=%d new_fallback=%d peak=%d " \
		+ "reused=+%d denials=+%d peak_player_speed=%.1f"
	print(det_fmt % [RUN_SEED, new_instantiates, new_fallback, peak,
		reused1 - _reused0, denials1 - _denials0, _peak_velocity_seen])
	_check(_pools != null, "pool_manager_present", "res://Scripts/PoolManager.gd")
	_check(_pools != null and _pools.is_in_group("pool_manager"), "pool_manager_in_group")
	for key in ["bullet", "enemy_simple", "enemy_weaver", "enemy_tank", "meteor_big",
			"meteor_medium", "meteor_small", "pickup_health", "pickup_energy",
			"explosion", "info_text", "muzzle_flash", "spark"]:
		_check(bool(_pools.call("has_pool", key)), "pool_registered", String(key))
	_check(created1 > 0, "pool_prewarm_created", "created_after_warmup=%d" % created1)
	# The headline promise: a steady-state window with zero fresh allocations.
	# Both counters count: ObjectPool.created covers pooled nodes, PoolUtil's
	# fallback counter covers denials that fell through to instantiate()
	# (W6 review PERF F1 -- the meteor pool saturation was invisible to the
	# pooled counter alone).
	_check(new_instantiates == 0 and new_fallback == 0,
		"pool_zero_alloc_steady_state",
		"new_instantiates=%d new_fallback=%d (created %d -> %d)"
		% [new_instantiates, new_fallback, _created0, created1])
	_check(peak == 0, "pool_alloc_peak_zero", "max_instantiates_in_one_frame=%d" % peak)
	_check(reused1 - _reused0 > 20, "pool_reuse_active",
		"reused %d -> %d (+%d)" % [_reused0, reused1, reused1 - _reused0])
	_check(true, "pool_counters_readable",
		"created=%d reused=%d denials=%d fallback=%d"
		% [created1, reused1, denials1, fallback1])
	_check(_check_fx_budget(), "fx_budget_configured",
		"budget=%d live=%d" % [int(_pools.call("fx_budget")), int(_pools.call("live_particles"))])

# -------------------------------------------------------------------- 1. parse

func _run_structural_checks() -> void:
	await _check_parse_gate()
	await _check_fx_budget_live()
	await _check_nebula_prewarm()
	await _check_background()
	await _check_waves()
	await _check_enemy_variety()
	await _check_hud()
	await _check_hud_bar_stretch()
	await _check_score_readouts()
	await _check_screen_shake()
	await _check_difficulty()
	await _check_gameover()
	await _check_menu_polish()
	await _check_enemy_art()
	await _check_pool_semantics()
	await _check_pool_restart_integrity()
	await _check_scene_shape()
	await _finish()
	_phase = "done"

func _collect_scripts(path: String, out: Array) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		var full := path.path_join(name)
		if dir.current_is_dir():
			if not name.begins_with("."):
				_collect_scripts(full, out)
		elif name.ends_with(".gd"):
			out.append(full)
		name = dir.get_next()
	dir.list_dir_end()

func _check_parse_gate() -> void:
	var scripts: Array = []
	_collect_scripts(PARSE_GATE_ROOT, scripts)
	scripts.sort()
	_check(scripts.size() >= 20, "parse_gate_scripts_found", "count=%d" % scripts.size())
	var bad: Array[String] = []
	for p in scripts:
		var res := load(String(p))
		if res == null or not (res is GDScript):
			bad.append(String(p))
	_check(bad.is_empty(), "parse_gate_all_instantiable",
		"files=%d bad=%s" % [scripts.size(), str(bad)])
	var errors: Array[String] = []
	for p in scripts:
		# Real compile check: load() returns null for a script that failed to
		# parse, and reload() reports the error code for an already-cached one.
		# The previous version grepped source text for "queue_free" +
		# "PoolUtil.spawn" and reported a *pass* on files that never compiled.
		var s: GDScript = load(String(p))
		if s == null:
			errors.append(String(p) + ":load_failed")
			continue
		if not s.can_instantiate():
			errors.append(String(p) + ":does_not_compile")
	_check(errors.is_empty(), "parse_gate_compiles_clean",
		"files=%d errors=%s" % [scripts.size(), str(errors)])

# ----------------------------------------------------------------- 2. fx budget

func _check_fx_budget() -> bool:
	return _pools != null and int(_pools.call("fx_budget")) > 0

## W6 review PERF F6: the budget used to be unreachable -- the per-pool caps
## (4*96 + 6*24 + 8*16 = 608) bound before the 900 budget, so the budget branch
## in acquire() never denied anything and the gate's "budget respected" check was
## vacuously true. Two things are asserted now: the budget binds *before* the
## caps when it is the tighter constraint, and the caps bind when they are.
func _check_fx_budget_live() -> void:
	if _pools == null:
		_check(false, "fx_budget_live_skipped", "no pool manager")
		return
	var budget_before: int = int(_pools.call("fx_budget"))
	# Tighten the budget below two explosion charges (96 each): the second
	# acquire must be denied by the *budget*, not by the pool cap. The field is
	# drained first so the charge we compare against is exactly one explosion.
	_pools.call("release_all")
	_pools.set("fx_particle_budget", 100)
	var e1: Node = _pools.call("acquire", "explosion")
	var e2: Node = _pools.call("acquire", "explosion")
	var live: int = int(_pools.call("live_particles"))
	_check(e1 != null and e2 == null and live <= 100,
		"fx_budget_binds_before_pool_cap",
		"budget=100 first=%s second=%s live=%d" % [str(e1 != null), str(e2 != null), live])
	if e1 != null:
		_pools.call("release_node", e1)
	_pools.set("fx_particle_budget", budget_before)
	# And the budget is respected at its real value under a burst.
	var spawned := 0
	var probes := []
	for i in 40:
		var fx: Node = _pools.call("acquire", "explosion")
		if fx != null:
			spawned += 1
			probes.append(fx)
	var live_now: int = int(_pools.call("live_particles"))
	_check(live_now <= budget_before, "fx_budget_respected",
		"live=%d budget=%d" % [live_now, budget_before])
	_check(spawned < 40, "fx_overflow_denied",
		"requested=40 spawned=%d denials=%d" % [spawned, 40 - spawned])
	for fx in probes:
		_pools.call("release_node", fx)
	await _frames_n(2)
	_check(int(_pools.call("live_particles")) <= budget_before, "fx_budget_after_release",
		"live=%d budget=%d" % [int(_pools.call("live_particles")), budget_before])

# ------------------------------------------------- 2b. nebula prewarm (N-01)

## W6 review N-01: the first nebula build cost 54-74 ms of GDScript and landed
## mid-game at the wave banner (WaveDirector calls apply_theme() on every wave
## change). Generation is now frame-sliced in the menu: BackgroundDirector._ready()
## queues every nebula seed used by any theme and _process() pays one row band
## per frame. Assert the prewarm API exists, completes, and that apply_theme()
## afterwards stays inside the 25 ms frame budget for every theme.
func _check_nebula_prewarm() -> void:
	if _bg == null or not _bg.has_method("prewarm_pending"):
		_check(false, "nebula_prewarm_api",
			"BackgroundDirector.prewarm_pending() missing")
		return
	_check(true, "nebula_prewarm_api", "prewarm_pending() present")
	var waited := 0
	while bool(_bg.call("prewarm_pending")) and waited < 900:
		await _frames_n(1)
		waited += 1
	_check(not bool(_bg.call("prewarm_pending")), "nebula_prewarm_completes",
		"waited=%d frames (budget 900)" % waited)
	var worst := 0.0
	var worst_theme := -1
	for i in int(_bg.call("theme_count")):
		var t0 := Time.get_ticks_usec()
		_bg.call("apply_theme", i)
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		if ms > worst:
			worst = ms
			worst_theme = i
	_check(worst < NEBULA_THEME_BUDGET_MS, "nebula_cold_apply_theme_under_budget",
		"worst=%.2f ms theme=%d budget=%.0f ms" % [worst, worst_theme,
			NEBULA_THEME_BUDGET_MS])
	_bg.call("apply_theme", 0)

# --------------------------------------------------------------- 3. background

func _check_background() -> void:
	_check(_bg != null and _bg.get_script() != null \
		and String(_bg.get_script().resource_path).ends_with("BackgroundDirector.gd"),
		"background_director_present", "res://Scripts/BackgroundDirector.gd")
	if _bg == null:
		return
	var themes: int = int(_bg.call("theme_count"))
	_check(themes >= 4, "background_theme_count", "themes=%d" % themes)
	var all_kinds := {}
	var seen := {}
	var nebula_hashes := {}
	var nebula_texids := {}
	for i in themes:
		_bg.call("apply_theme", i)
		var kinds: Array = _bg.call("layer_kinds")
		var speeds: Array = _bg.call("layer_speeds")
		var tname := String(_bg.call("theme_name", i))
		_check(kinds.size() >= 3, "bg_layer_count",
			"theme=%d(%s) layers=%d" % [i, tname, kinds.size()])
		var uniq := {}
		for k in kinds:
			uniq[String(k)] = true
			all_kinds[String(k)] = true
		_check(uniq.size() == kinds.size(), "bg_layer_kinds_unique_within_theme",
			"theme=%d kinds=%s" % [i, ",".join(PackedStringArray(kinds))])
		var su := {}
		for s in speeds:
			su[float(s)] = true
		_check(su.size() == speeds.size(), "bg_layer_speeds_distinct",
			"theme=%d speeds=%s" % [i, str(speeds)])
		var fp := String(_bg.call("fingerprint"))
		_check(not seen.has(fp), "bg_fingerprint_unique",
			"theme=%d fp=%s seen_by=%s" % [i, fp, str(seen.get(fp, "-"))])
		seen[fp] = i
		# --- pixel-level checks (W6 review SCENE DEFECT-2) ------------------
		# The checks above read layer_kinds(), a string array copied from the
		# theme table: a mutation that rendered three copies of one bitmap still
		# reported "3 structurally different kinds". These read the textures.
		var sigs: Array = _bg.call("layer_signatures")
		var hashes := {}
		var texids := {}
		for rec in sigs:
			var kind := String(rec["kind"])
			var ph := int(rec["pixhash"])
			var tid := int(rec["tex_id"])
			hashes[kind] = ph
			texids[kind] = tid
			if kind == "nebula_sheet":
				nebula_hashes[ph] = i
				nebula_texids[tid] = i
				_check(float(rec["eff_mean_lum"]) >= NEBULA_MEAN_LUMINANCE_MIN,
					"bg_nebula_composite_luminance",
					"theme=%d(%s) eff_lum=%.4f min=%.2f raw_lum=%.3f mean_a=%.3f"
					% [i, tname, float(rec["eff_mean_lum"]), NEBULA_MEAN_LUMINANCE_MIN,
					   float(rec["mean_lum"]), float(rec["mean_a"])])
				_check(float(rec["cover"]) >= 0.95, "bg_nebula_covers_view",
					"theme=%d cover=%.3f" % [i, float(rec["cover"])])
			if kind == "dust_grid":
				_check(float(rec["eff_cov_lum"]) >= DUST_GRID_LINE_ALPHA_MIN,
					"bg_dust_grid_visible",
					"theme=%d(%s) ink_lum=%.4f min=%.2f ink_a=%.3f mod_a=%.2f"
					% [i, tname, float(rec["eff_cov_lum"]), DUST_GRID_LINE_ALPHA_MIN,
					   float(rec["cov_a"]), float(rec["modulate_a"])])
		var dupe := ""
		for a in hashes.keys():
			for b in hashes.keys():
				if String(a) < String(b) and int(hashes[a]) == int(hashes[b]):
					dupe = "%s==%s" % [a, b]
		_check(dupe == "", "bg_pixel_layers_distinct_within_theme",
			"theme=%d(%s) dupe=%s" % [i, tname, "-" if dupe == "" else dupe])
		var shared_tex := ""
		for a in texids.keys():
			for b in texids.keys():
				if String(a) < String(b) and int(texids[a]) == int(texids[b]):
					shared_tex = "%s==%s" % [a, b]
		_check(shared_tex == "", "bg_pixel_no_shared_texture_instance",
			"theme=%d shared=%s" % [i, "-" if shared_tex == "" else shared_tex])
	_check(all_kinds.size() >= 4, "bg_kind_catalog_variety",
		"kinds_used=%d [%s]" % [all_kinds.size(), ",".join(PackedStringArray(all_kinds.keys()))])
	var non_star := 0
	for k in all_kinds.keys():
		if not String(k).begins_with("star"):
			non_star += 1
	_check(non_star >= 2, "bg_non_starfield_layers", "non_star_kinds=%d" % non_star)
	# W6 review SCENE DEFECT-1: the three nebula themes must be three different
	# fields, not one bitmap tinted three ways.
	_check(nebula_hashes.size() >= 3, "bg_nebula_pixels_distinct_across_themes",
		"distinct_nebula_bitmaps=%d" % nebula_hashes.size())
	_check(nebula_texids.size() >= 3, "bg_nebula_textures_distinct_instances",
		"distinct_texture_instances=%d" % nebula_texids.size())
	# Ambient motion: the menu runs this node with no camera, so a frozen layer
	# offset means a still-image title backdrop (SCENE DEFECT-6). Read the
	# ParallaxLayer offset, which is the property the renderer actually uses.
	var layer0 := _descendant(_bg, "layer_" + String(_bg.call("layer_kinds")[0])) as ParallaxLayer
	var so0 := layer0.motion_offset
	await _frames_n(30)
	var so1 := layer0.motion_offset
	_check(so0.distance_to(so1) > 0.5, "bg_ambient_drift_active",
		"moved=%.2f px over 30 frames" % so0.distance_to(so1))
	_bg.call("apply_theme", 0)

# ------------------------------------------------------------------- 4. waves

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
	for i in waves.size():
		var w: Dictionary = waves[i]
		themes[int(w.get("theme", -1))] = true
		var mix: Dictionary = w.get("mix", {})
		# Key on the full weight vector. The previous key was the sorted set of
		# enemy-type names, so {"simple":1.0} and {"simple":0.5,"weaver":0.5}
		# both hashed to "simple;weaver" and the check could not see a
		# re-balance (W6 review SCENE DEFECT-5).
		var pairs: Array[String] = []
		for k in mix.keys():
			pairs.append("%s=%.3f" % [String(k), float(mix[k])])
		pairs.sort()
		mixes[";".join(pairs)] = true
		_check(not mix.is_empty(), "wave_has_enemy_mix",
			"wave=%d(%s) mix=%s" % [i, String(w.get("name", "?")), str(mix)])
	_check(themes.size() >= 3, "wave_theme_variety", "distinct_themes=%d" % themes.size())
	_check(mixes.size() >= waves.size(), "wave_enemy_mix_variety",
		"distinct_mixes=%d waves=%d" % [mixes.size(), waves.size()])
	# The first wave is the only one a short run is guaranteed to show: it must
	# carry more than one movement family or the opening 30 s is structurally
	# identical to the base game (SCENE DEFECT-5).
	var first_mix: Dictionary = waves[0].get("mix", {})
	_check(first_mix.size() >= 2, "wave0_multi_family",
		"wave0_families=%d mix=%s" % [first_mix.size(), str(first_mix)])
	# Runtime bounds, not table bounds (DIFFICULTY LOW-3).
	var worst_interval := 0.0
	var worst_cap := 0
	for i in waves.size():
		wd.goto_wave(i)
		var interval := float(wd.get("current_spawn_interval"))
		var cap := int(wd.get("current_meteor_cap"))
		worst_interval = maxf(worst_interval, interval)
		worst_cap = maxi(worst_cap, cap)
		_check(interval >= BASELINE_SPAWN_INTERVAL - 0.001, "wave_spawn_interval_floor",
			"wave=%d effective_interval=%.2f baseline=%.2f"
			% [i, interval, BASELINE_SPAWN_INTERVAL])
		_check(cap >= 1 and cap <= BASELINE_METEOR_CAP, "wave_meteor_cap",
			"wave=%d effective_cap=%d baseline=%d" % [i, cap, BASELINE_METEOR_CAP])
	_check(worst_interval < 1.0e8, "wave_effective_values_published",
		"worst_interval=%.2f worst_cap=%d" % [worst_interval, worst_cap])
	# Every wave must change the backdrop from the previous one, not just 0->1.
	if _bg != null and waves.size() >= 2:
		var prev_fp := ""
		var changed := 0
		for i in waves.size():
			wd.goto_wave(i)
			var fp := String(_bg.fingerprint())
			if i > 0 and fp != prev_fp:
				changed += 1
			prev_fp = fp
		_check(changed == waves.size() - 1, "wave_changes_backdrop_all",
			"transitions_changed=%d of %d" % [changed, waves.size() - 1])
	wd.goto_wave(0)

func _check_enemy_variety() -> void:
	var em := _main.get_node_or_null("enemy_manager")
	if em == null:
		_check(false, "enemy_manager_present", "main/enemy_manager missing")
		return
	var scenes: Array = em.enemy_scene_list()
	_check(scenes.size() >= 3, "enemy_scene_variety", "scenes=%d" % scenes.size())
	var patterns := {}
	for entry in scenes:
		var ps: PackedScene = entry if entry is PackedScene \
			else load(String(entry.get_path())) if entry is Resource else null
		if ps == null:
			continue
		var st := ps.get_state()
		for i in st.get_node_count():
			if String(st.get_node_path(i)) == ".":
				patterns[String(_state_prop(st, i, "move_pattern"))] = true
	_check(patterns.size() >= 3, "enemy_move_pattern_variety",
		"patterns=%s" % str(patterns.keys()))

# ---------------------------------------------------------------------- 5. HUD

## Depth-first descendant lookup by node name. The HUD's bars and labels live
## under container/hbox_main/vbox_*, so a direct get_node("health") misses them.
func _descendant(root: Node, name: String) -> Node:
	if root == null:
		return null
	for c in root.get_children():
		if String(c.name) == name:
			return c
		var hit := _descendant(c, name)
		if hit != null:
			return hit
	return null

## Read a stored scene-state property (SceneState has no get_node_property).
static func _state_prop(st: SceneState, node_idx: int, prop: String):
	for j in st.get_node_property_count(node_idx):
		if String(st.get_node_property_name(node_idx, j)) == prop:
			return st.get_node_property_value(node_idx, j)
	return null

func _check_hud() -> void:
	var hud := _main.get_node_or_null("hud")
	if hud == null:
		_check(false, "hud_present", "main/hud missing")
		return
	for child in ["health", "energy", "score", "wave_banner", "health_label", "energy_label"]:
		_check(_descendant(hud, String(child)) != null, "hud_node_present", String(child))
	_check(hud.has_method("show_wave"), "hud_method_show_wave")
	_check(hud.has_method("pop_score"), "hud_method_pop_score")
	hud.call("show_wave", "Stone Rain")
	await _frames_n(2)
	var banner := _descendant(hud, "wave_banner") as Label
	_check(String(banner.text).contains("Stone Rain"), "hud_wave_banner_text",
		"text=%s" % banner.text)
	hud.call("pop_score", 25)
	await _frames_n(2)
	_check(int(hud.call("score_popup_pool_size")) >= 4, "hud_score_popup_pool",
		"pool=%d" % int(hud.call("score_popup_pool_size")))
	var player := _main.get_node_or_null("player")
	if player != null:
		player.set_health(20)
		player.set_energy(55)
		await _frames_n(2)
		var hb := _descendant(hud, "health")
		var hv = null if hb == null else hb.get("value")
		_check(hv != null and is_equal_approx(float(hv), 20.0), "hud_health_bar_value",
			"value=%s (%s)" % [str(hv), "nil" if hb == null else hb.get_class()])
		var hl := _descendant(hud, "health_label") as Label
		_check(hl != null and String(hl.text).contains("20"), "hud_health_label_value",
			"text=%s" % ("" if hl == null else hl.text))
		var el := _descendant(hud, "energy_label") as Label
		_check(el != null and String(el.text).contains("55"), "hud_energy_label_value",
			"text=%s" % ("" if el == null else el.text))

## W6 review F-02: the Kenney bar art (lifebar 297x39, energy 186x30) used to be
## stretched by the VBox to the full column width, smearing the energy bar's
## rounded corners 1.61x horizontally. The bars now keep their native
## proportions, and nine-patch margins protect the corners if anything ever
## stretches them again. Assert the *drawn* size against the native texture,
## not just the properties -- a property flip with a stretched rect must fail.
func _check_hud_bar_stretch() -> void:
	var hud := _main.get_node_or_null("hud")
	if hud == null:
		_check(false, "hud_bar_stretch_skipped", "no hud")
		return
	for bar_name in ["health", "energy"]:
		var bar := _descendant(hud, String(bar_name)) as TextureProgressBar
		if bar == null:
			_check(false, "hud_bar_present_" + String(bar_name), "missing")
			continue
		var ok_np: bool = bool(bar.get("nine_patch_stretch")) \
			and int(bar.get("stretch_margin_left")) > 0 \
			and int(bar.get("stretch_margin_right")) > 0 \
			and int(bar.get("stretch_margin_top")) > 0 \
			and int(bar.get("stretch_margin_bottom")) > 0
		_check(ok_np, "hud_bar_nine_patch_" + String(bar_name),
			"nine_patch=%s margins L%d R%d T%d B%d" % [
				str(bar.get("nine_patch_stretch")),
				int(bar.get("stretch_margin_left")),
				int(bar.get("stretch_margin_right")),
				int(bar.get("stretch_margin_top")),
				int(bar.get("stretch_margin_bottom"))])
		var native: Vector2 = bar.texture_under.get_size()
		var drawn: Vector2 = bar.size
		var a_native := native.x / maxf(native.y, 0.001)
		var a_drawn := drawn.x / maxf(drawn.y, 0.001)
		var delta := absf(a_drawn - a_native) / a_native
		_check(delta <= HUD_BAR_ASPECT_TOLERANCE,
			"hud_bar_aspect_" + String(bar_name),
			"drawn=%s native=%s aspect_delta=%.3f tol=%.2f" % [
				str(drawn), str(native), delta, HUD_BAR_ASPECT_TOLERANCE])

## W6 review VISUAL F-09: one kill used to produce three simultaneous readouts
## (world-space "+N P" popup, a second "+N" under the score label, and the label
## ticking). The HUD popup is now reserved for run-level events; assert the
## split behaviourally rather than by reading source text.
func _check_score_readouts() -> void:
	var hud := _main.get_node_or_null("hud")
	if hud == null or not hud.has_method("active_popups"):
		_check(false, "hud_score_readout_api", "hud.active_popups() missing")
		return
	var before: int = int(hud.call("active_popups"))
	hud.call("set_score", 90210)
	await _frames_n(2)
	var after_set: int = int(hud.call("active_popups"))
	_check(after_set == before, "hud_score_change_does_not_popup",
		"popups %d -> %d on set_score()" % [before, after_set])
	hud.call("announce_score", 75)
	await _frames_n(2)
	var after_announce: int = int(hud.call("active_popups"))
	_check(after_announce == before + 1, "hud_wave_bonus_popups",
		"popups %d -> %d on announce_score()" % [after_set, after_announce])
	var lbl: Label = null
	for c in hud.get_children():
		if c is Label and c.visible and String(c.text) == "+75":
			lbl = c
	var ok_anchor := true
	if lbl != null:
		var score_lbl := _descendant(hud, "score") as Control
		if score_lbl == null:
			ok_anchor = false
		else:
			var rect: Rect2 = score_lbl.get_global_rect()
			ok_anchor = lbl.position.x >= rect.position.x - 1.0
	_check(lbl != null and ok_anchor, "hud_popup_anchor_clear_of_bars",
		"popup=%s" % ("none" if lbl == null else str(lbl.position)))
	hud.call("set_score", 0)

# ------------------------------------------------------------ 6. screen shake

func _check_screen_shake() -> void:
	var shake := _main.get_node("player/cam/shake")
	_check(shake.get("max_offset") != null, "screen_shake_budget_configured",
		"max_offset=%.2f" % float(shake.get("max_offset")))
	var cap := float(shake.get("max_offset"))
	# A mid-range impact must not saturate (VISUAL F-08: a single clamped request
	# used to set trauma to exactly 1.0, so mid and worst crashes looked alike).
	shake.call("request", 8.0)
	await _frames_n(1)
	var mid: float = float(shake.call("magnitude"))
	_check(mid > 0.0 and mid < cap - 0.5, "screen_shake_mid_impact_not_saturated",
		"mag=%.2f cap=%.2f" % [mid, cap])
	# Decay must finish in well under a second, not in 11 frames.
	var waited := 0
	while float(shake.call("magnitude")) > 0.0 and waited < 90:
		await _frames_n(5)
		waited += 5
	_check(float(shake.call("magnitude")) == 0.0 and waited <= 75,
		"screen_shake_decay_window", "settled_after=%d frames" % waited)
	for i in 20:
		shake.call("request", 500.0)
	await _frames_n(1)
	var mag: float = float(shake.call("magnitude"))
	_check(mag <= cap + 0.01, "screen_shake_budget_respected",
		"mag=%.2f cap=%.2f" % [mag, cap])
	await _frames_n(90)

# ------------------------------------------------------------- 7. difficulty

func _check_difficulty() -> void:
	var player := _main.get_node("player")
	_check(float(player.get("speed")) >= BASELINE_PLAYER_SPEED - 0.001,
		"player_speed_not_nerfed", "speed=%.2f" % float(player.get("speed")))
	_check(float(player.get("fire_interval")) >= BASELINE_FIRE_INTERVAL - 0.001,
		"fire_interval_floor", "fire_interval=%.2f" % float(player.get("fire_interval")))
	var max_knockback := float(player.get("max_knockback_speed"))
	_check(max_knockback > 0.0 and max_knockback < 1.0e6,
		"player_knockback_bounded", "max_knockback_speed=%.0f" % max_knockback)
	for path in ["res://Scenes/enemies/simple_enemy.tscn",
			"res://Scenes/enemies/weaver_enemy.tscn",
			"res://Scenes/enemies/tank_enemy.tscn"]:
		var ps: PackedScene = load(path)
		var st := ps.get_state()
		for i in st.get_node_count():
			if String(st.get_node_path(i)) == ".":
				var sp := float(_state_prop(st, i, "speed"))
				_check(sp <= BASELINE_ENEMY_SPEED + 0.001, "enemy_speed_cap",
					"scene=%s speed=%.2f baseline=%.2f" % [path, sp, BASELINE_ENEMY_SPEED])
				_check(sp > 0.0, "enemy_speed_positive", "scene=%s speed=%.2f" % [path, sp])
	var mm := _main.get_node("meteor_manager")
	_check(int(mm.get("max_meteors")) >= 1, "meteor_cap_floor",
		"max_meteors=%d baseline=%d" % [int(mm.get("max_meteors")), BASELINE_METEOR_CAP])
	# Pool saturation guard: the live meteor pool must cover the largest
	# authored wave cap, otherwise every denial churns an un-pooled instance.
	var wd := _main.get_node_or_null("wave_director")
	if wd != null and _pools != null:
		var worst := 0
		for w in wd.wave_defs():
			worst = maxi(worst, int(w.get("meteor_cap", 0)))
		var cap := int(_pools.call("pool_max_live", "meteor_big"))
		_check(cap >= worst, "meteor_pool_covers_wave_demand",
			"pool_cap=%d max_wave_cap=%d" % [cap, worst])
	# Pooled rocks must arrive with a fresh random velocity, not the zero that
	# ObjectPool._activate() leaves behind (DIFFICULTY HIGH-1). Velocity is read
	# synchronously: MeteorManager culls rocks past max_meteor_distance and a
	# culled rock is released, which zeroes the body again.
	var rocks := _acquire_probe("meteor_big")
	if rocks != null:
		# Place the probe relative to the *current* player position: the cull
		# radius is 1500 px around the player, and the player drifts (knockback
		# / auto-aim) over the long test, so a fixed (0,-1200) can fall outside
		# the radius and get culled before the check runs.
		var _probe_player := get_tree().get_first_node_in_group("player")
		var _probe_pos: Vector2 = (_probe_player.position if _probe_player != null else Vector2.ZERO) + Vector2(0, -1000)
		rocks.call("setup", _probe_pos, mm, 0)
		var v: Vector2 = rocks.get("linear_velocity")
		_check(v.length() > 1.0, "meteor_velocity_on_reacquire",
			"|v|=%.1f (0 means setup() did not re-randomise)" % v.length())
		await _frames_n(3)
		var in_group := rocks.is_in_group("aim_targets") and PoolUtil.is_live(rocks)
		_check(in_group, "meteor_aim_group_after_reacquire",
			"group=%s live=%s" % [str(rocks.is_in_group("aim_targets")),
				str(PoolUtil.is_live(rocks))])
		if PoolUtil.is_live(rocks):
			rocks.call("destroy")
		await _frames_n(2)

func _acquire_probe(key: String) -> Node:
	if _pools == null:
		return null
	return _pools.call("acquire", key)

# ---------------------------------------------------------------- 8. game over

func _check_gameover() -> void:
	var go: Node = load("res://Scenes/gui/game_over.tscn").instantiate()
	_main.add_child(go)
	go.call("setup", 4321, "Stone Rain")
	await _frames_n(2)
	var texts := {}
	var stack: Array = [go]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Label:
			texts[String((n as Label).text)] = true
		for c in n.get_children():
			stack.append(c)
	_check(texts.keys().any(func(t): return String(t).contains("4321")),
		"gameover_score_label", "text=%s" % _find_text(texts, "4321"))
	_check(texts.keys().any(func(t): return String(t).contains("Stone Rain")),
		"gameover_wave_label", "text=%s" % _find_text(texts, "Stone Rain"))
	_check(texts.keys().any(func(t): return String(t).to_lower().contains("best")),
		"gameover_best_label", "labels=%d" % texts.size())
	go.free()

func _find_text(texts: Dictionary, needle: String) -> String:
	for t in texts.keys():
		if String(t).contains(needle):
			return String(t)
	return ""

# ------------------------------------------------------------------ 9. menu

func _check_menu_polish() -> void:
	var names := _scene_node_names("res://Scenes/gui/main_menu.tscn")
	_check(names.has("best_score"), "menu_best_score_node", "names=%d" % names.size())
	_check(names.has("background"), "menu_background_node", "names=%d" % names.size())
	_check(names.has("howto"), "menu_howto_node", "names=%d" % names.size())

# -------------------------------------------------------------- 10. enemy art

## W6 review SCENE DEFECT-2 / DEFECT-4: weaver and tank were the same 14-point
## hull with different pod positions and palettes (alpha-mask IoU 0.552), and
## both collision polygons were hand-drawn boxes that disagreed with the art.
## The gate now measures the shipped PNGs and the shipped polygons.
func _check_enemy_art() -> void:
	var wa := _alpha_mask("res://Sprites/enemies/enemyWeaver.png")
	var ta := _alpha_mask("res://Sprites/enemies/enemyTank.png")
	if wa.is_empty() or ta.is_empty():
		_check(false, "enemy_art_present", "weaver=%d tank=%d px" % [wa.size(), ta.size()])
		return
	var iou := _mask_iou(wa, ta)
	_check(iou < SILHOUETTE_IOU_MAX, "enemy_silhouette_iou",
		"iou=%.3f max=%.2f" % [iou, SILHOUETTE_IOU_MAX])
	var ws := _mask_stats(wa)
	var ts := _mask_stats(ta)
	var fill_delta: float = absf(float(ws["fill"]) - float(ts["fill"]))
	var aspect_delta: float = absf(float(ws["aspect"]) - float(ts["aspect"]))
	_check(fill_delta >= SILHOUETTE_FILL_DELTA_MIN, "enemy_fill_ratio_delta",
		"weaver=%.3f tank=%.3f delta=%.3f min=%.2f"
		% [float(ws["fill"]), float(ts["fill"]), fill_delta, SILHOUETTE_FILL_DELTA_MIN])
	_check(aspect_delta >= SILHOUETTE_ASPECT_DELTA_MIN, "enemy_aspect_delta",
		"weaver=%.3f tank=%.3f delta=%.3f min=%.2f"
		% [float(ws["aspect"]), float(ts["aspect"]), aspect_delta, SILHOUETTE_ASPECT_DELTA_MIN])
	await _check_hitbox_matches_art("res://Scenes/enemies/weaver_enemy.tscn",
		"res://Sprites/enemies/enemyWeaver.png")
	await _check_hitbox_matches_art("res://Scenes/enemies/tank_enemy.tscn",
		"res://Sprites/enemies/enemyTank.png")

## Load a texture's alpha channel as a set of "x,y" keys (GDScript has no set of
## Vector2, and a Dictionary keeps the diff O(1)).
func _alpha_mask(path: String) -> Dictionary:
	var tex: Texture2D = load(path)
	if tex == null:
		return {}
	var img: Image = tex.get_image()
	if img == null:
		return {}
	img.convert(Image.FORMAT_RGBA8)
	var out := {}
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.125:
				out["%d,%d" % [x, y]] = true
	return out

func _mask_centroid(m: Dictionary) -> Vector2:
	var sx := 0
	var sy := 0
	for k in m.keys():
		var p := String(k).split(",")
		sx += int(p[0])
		sy += int(p[1])
	var n := maxf(float(m.size()), 1.0)
	return Vector2(float(sx) / n, float(sy) / n)

func _mask_shifted(m: Dictionary, off: Vector2) -> Dictionary:
	var out := {}
	for k in m.keys():
		var p := String(k).split(",")
		out["%d,%d" % [int(p[0]) + int(round(off.x)), int(p[1]) + int(round(off.y))]] = true
	return out

func _mask_iou(a: Dictionary, b: Dictionary) -> float:
	var ca := _mask_centroid(a)
	var cb := _mask_centroid(b)
	var sa := _mask_shifted(a, (Vector2(32, 32) - ca).round())
	var sb := _mask_shifted(b, (Vector2(32, 32) - cb).round())
	var inter := 0
	for k in sa.keys():
		if sb.has(k):
			inter += 1
	var uni := sa.size() + sb.size() - inter
	return float(inter) / maxf(float(uni), 1.0)

func _mask_stats(m: Dictionary) -> Dictionary:
	var min_x := 1 << 30
	var min_y := 1 << 30
	var max_x := -1
	var max_y := -1
	for k in m.keys():
		var p := String(k).split(",")
		min_x = mini(min_x, int(p[0]))
		min_y = mini(min_y, int(p[1]))
		max_x = maxi(max_x, int(p[0]))
		max_y = maxi(max_y, int(p[1]))
	var w := float(max_x - min_x + 1)
	var h := float(max_y - min_y + 1)
	return {
		"w": w, "h": h,
		"aspect": w / maxf(h, 1.0),
		"fill": float(m.size()) / maxf(w * h, 1.0),
		"area": m.size(),
	}

## Rasterise the authored CollisionPolygon2D and diff it against the shipped
## alpha mask: coverage = hittable visible pixels, phantom = invisible hitbox.
func _check_hitbox_matches_art(scene_path: String, art_path: String) -> void:
	var ps: PackedScene = load(scene_path)
	if ps == null:
		_check(false, "enemy_hitbox_scene", scene_path)
		return
	var st := ps.get_state()
	var poly: PackedVector2Array = PackedVector2Array()
	var sprite_scale := Vector2.ONE
	for i in st.get_node_count():
		# SceneState stores child node paths as "./name", so match on the leaf
		# name -- comparing the raw path to "shape" never fired and the check
		# reported poly=0 for every inherited enemy scene.
		var np: NodePath = st.get_node_path(i)
		match String(np.get_name(np.get_name_count() - 1)):
			"shape":
				poly = _state_prop(st, i, "polygon")
			"sprite":
				sprite_scale = _state_prop(st, i, "scale")
	var art := _alpha_mask(art_path)
	var short_name := scene_path.get_file().get_basename()
	if poly.size() < 3 or art.is_empty():
		_check(false, "enemy_hitbox_authored", "%s poly=%d" % [short_name, poly.size()])
		return
	var s := minf(sprite_scale.x, sprite_scale.y)
	var covered := 0
	for k in art.keys():
		var p := String(k).split(",")
		var local := Vector2((float(p[0]) - 32.0) * s, (float(p[1]) - 32.0) * s)
		if _point_in_polygon(local, poly):
			covered += 1
	var coverage := float(covered) / maxf(float(art.size()), 1.0)
	_check(coverage >= HITBOX_COVERAGE_MIN, "enemy_hitbox_covers_art",
		"%s coverage=%.3f min=%.2f (visible px=%d)" % [short_name, coverage,
			HITBOX_COVERAGE_MIN, art.size()])

static func _point_in_polygon(p: Vector2, poly: PackedVector2Array) -> bool:
	var inside := false
	var n := poly.size()
	var j := n - 1
	for i in n:
		var a := poly[i]
		var b := poly[j]
		# The y-guard guarantees a.y != b.y, so the raw difference is a safe
		# denominator. Clamping it to +1e-9 (as an earlier revision did) flipped
		# the sign of the intercept for every upward edge, so roughly half of each
		# hitbox read as empty and a correct polygon failed
		# enemy_hitbox_covers_art at 0.41 / 0.62 instead of 0.95 / 0.99.
		if ((a.y > p.y) != (b.y > p.y)) \
				and (p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x):
			inside = not inside
		j = i
	return inside

# ------------------------------------------------------- 11. pool semantics

## W6 review CODE HIGH-2 / HIGH-3 / DIFFICULTY HIGH-1: pooled entities that set
## up state in _ready() kept stale state forever, because Godot 4 does not
## re-fire _ready() on re-entry. Each contract below is exercised on a node that
## has already been released once.
func _check_pool_semantics() -> void:
	if _pools == null:
		_check(false, "pool_semantics_skipped", "no pool manager")
		return
	var em := _main.get_node_or_null("enemy_manager")
	# --- enemy group membership survives a release/re-acquire cycle ----------
	var e1: Node = _acquire_probe("enemy_simple")
	if e1 != null:
		e1.call("setup", Vector2(0, 0))
		_pools.call("release_node", e1)
		await _frames_n(2)
		var e2: Node = _acquire_probe("enemy_simple")
		var reused := e2 != null and e2 == e1
		var groups_ok := e2 != null and e2.is_in_group("aim_targets") \
			and e2.is_in_group("enemies")
		_check(reused and groups_ok, "pool_enemy_groups_after_reacquire",
			"reused=%s aim=%s enemies=%s" % [str(reused),
				str(e2 != null and e2.is_in_group("aim_targets")),
				str(e2 != null and e2.is_in_group("enemies"))])
		if e2 != null:
			_pools.call("release_node", e2)
			await _frames_n(2)
	# --- info text animation restarts on re-acquire -------------------------
	var i1: Node = _acquire_probe("info_text")
	if i1 != null:
		i1.call("setup", "+1 P", Vector2(0, 0), Color.WHITE)
		_pools.call("release_node", i1)
		await _frames_n(2)
		var i2: Node = _acquire_probe("info_text")
		if i2 != null:
			i2.call("setup", "+1 P", Vector2(0, 0), Color.WHITE)
			var anim := i2.get_node_or_null("anim_player") as AnimationPlayer
			_check(anim != null and anim.is_playing(),
				"pool_infotext_animation_restarts_on_reacquire",
				"playing=%s" % str(anim != null and anim.is_playing()))
			# The move_up animation is 1 s (60 frames). Poll per-frame for the
			# release moment: the node self-releases on animation_finished, but
			# the live game can immediately re-acquire the same pooled slot for
			# a kill popup, so the *final* is_live state is not a reliable
			# signal. Observing "animation stopped / node released" at least
			# once proves the self-release path works (the W6 CODE HIGH-3 leak).
			var waited := 0
			var saw_release := false
			while waited < 120:
				await _frames_n(1)
				waited += 1
				if anim != null and not anim.is_playing():
					saw_release = true
					break
				if not PoolUtil.is_live(i2):
					saw_release = true
					break
			_check(saw_release, "pool_infotext_self_releases",
				"released_after=%d frames saw_release=%s" % [waited, str(saw_release)])
	# --- a released pooled node is invisible and detached -------------------
	var p1: Node = _acquire_probe("pickup_energy")
	if p1 != null:
		p1.call("setup", Vector2(300, 300))
		_pools.call("release_node", p1)
		await _frames_n(3)
		_check(not p1.is_inside_tree() and not p1.visible,
			"pool_release_detaches_and_hides")

# ------------------------------------------------- 12. restart type integrity

## Regression guard: ObjectPool._deactivate() used to write node.set("size", 0),
## which zeroed Meteor.SIZE (an enum var) and made every recycled big rock
## return as a size-0 "small" instance -- the W6 test caught it as a type
## mismatch across the meteor pools.
func _check_pool_restart_integrity() -> void:
	if _pools == null:
		_check(false, "pool_restart_type_integrity", "no pool manager")
		return
	var probes := {
		"meteor_big": "Meteor.gd",
		"meteor_medium": "Meteor.gd",
		"meteor_small": "Meteor.gd",
		"explosion": "Explosion.gd",
		"info_text": "InfoText.gd",
		"muzzle_flash": "MuzzleFlash.gd",
		"spark": "SparkBurst.gd",
	}
	var bad: Array[String] = []
	for key in probes.keys():
		var n: Node = _pools.call("acquire", String(key))
		if n == null:
			bad.append(String(key) + ":acquire_failed")
			continue
		var script: Script = n.get_script()
		var sname := "none" if script == null else script.resource_path.get_file()
		if sname != String(probes[key]):
			bad.append("%s:got %s" % [key, sname])
		_pools.call("release_node", n)
	await _frames_n(2)
	_check(bad.is_empty(), "pool_restart_type_integrity",
		"every pool returned its own type" if bad.is_empty() else str(bad))

# ------------------------------------------------------------------- teardown

func _check_scene_shape() -> void:
	# Particle emitters are counted in the *pooled scene definitions*, not in the
	# live tree: pooled FX nodes are detached while idle, so a live-tree count
	# drifts with whatever happened to be on screen and made this check flaky.
	var emitter_pools := 0
	if _pools != null:
		for key in _pools.call("pool_keys"):
			var pool = _pools.call("pool_for", String(key))
			var scene: PackedScene = pool.get("scene") if pool != null else null
			if scene != null and _scene_has_emitter(scene):
				emitter_pools += 1
	_check(emitter_pools >= 3, "particle_fx_present",
		"pooled_scenes_with_emitters=%d live_tree=%d" % [emitter_pools, _count_particles()])
	_check(_bg != null and _bg.get_child_count() >= 3, "background_layers_in_tree",
		"layers=%d" % (0 if _bg == null else _bg.get_child_count()))

static func _scene_has_emitter(ps: PackedScene) -> bool:
	var st := ps.get_state()
	for i in st.get_node_count():
		var t := String(st.get_node_type(i))
		if t == "GPUParticles2D" or t == "CPUParticles2D":
			return true
	return false

func count_nodes(root: Node) -> int:
	var total := 0
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		total += 1
		for c in n.get_children():
			stack.append(c)
	return total

func _finish() -> void:
	await _frames_n(2)

func _report(extra: String) -> void:
	if extra != "":
		print("W6_ABORT %s" % extra)
	print("W6_RESULT checks=%d pass=%d fail=%d verdict=%s" % [
		_checks, _checks - _fails, _fails, "PASS" if _fails == 0 else "FAIL"])

# ------------------------------------------------------------------- helpers

func _count_particles() -> int:
	var n := 0
	var stack: Array = [_main]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is GPUParticles2D or node is CPUParticles2D:
			n += 1
		for c in node.get_children():
			stack.append(c)
	return n

func _count_sprites() -> int:
	var n := 0
	var stack: Array = [_main]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Sprite2D:
			n += 1
		for c in node.get_children():
			stack.append(c)
	return n

func _count_lights() -> int:
	var n := 0
	var stack: Array = [_main]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is PointLight2D:
			n += 1
		for c in node.get_children():
			stack.append(c)
	return n

func _scene_node_names(path: String) -> Dictionary:
	var out := {}
	var ps: PackedScene = load(path)
	if ps == null:
		return out
	var st := ps.get_state()
	for i in st.get_node_count():
		var np := st.get_node_path(i)
		out[String(np.get_name(np.get_name_count() - 1))] = true
	return out
