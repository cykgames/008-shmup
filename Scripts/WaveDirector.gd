extends Node
## Wave / level director (008-shmup W6 richness pass).
##
## The base game had one endless configuration: a 1 s spawn timer firing the
## single SIMPLE enemy plus MeteorManager up to 50 rocks. This turns the run
## into a rotating set of waves, each of which changes three *structural*
## things at once:
##   * backdrop theme (different layer kinds, see BackgroundThemes)
##   * enemy mix + movement patterns (straight / weave / hold)
##   * meteor density cap
##
## Difficulty contract (asserted by tools/w6_polish_test.gd): no wave may
## spawn faster than the baseline 1.0 s timer, no wave may exceed the baseline
## 50-meteor cap, and no enemy speed may exceed the baseline 5.0 px/tick.
## Waves only change *what* appears, never how fast the player has to react.
##
## The contract is enforced twice: the table is authored inside it, and
## goto_wave() clamps every field it reads (W6 review DIFFICULTY LOW-3 -- the
## previous code passed wave["spawn_interval"] / wave["meteor_cap"] straight to
## the managers, so a single bad table edit would silently break the guarantee
## the header promises). The clamped values are published as
## current_spawn_interval / current_meteor_cap so a test can assert on what
## actually runs, not on what the table says.

class_name WaveDirector

## Baseline reaction-time and density ceilings from the pre-W6 game.
const BASELINE_SPAWN_INTERVAL := 1.0
const BASELINE_METEOR_CAP := 50

const WAVES: Array = [
	{
		# Wave 0 is the only configuration a short run is guaranteed to show, so
		# it carries two movement families rather than one: the previous
		# {"simple": 1.0} mix meant the first 30 s -- and every run that ends
		# early -- looked structurally identical to the base game (W6 review
		# SCENE DEFECT-5). The weaver is *slower* than the simple chaser
		# (speed 4.0 vs 5.0), so this adds variety without adding difficulty.
		"name": "First Contact", "theme": 0, "duration": 30.0,
		"mix": {"simple": 0.8, "weaver": 0.2}, "spawn_interval": 1.0, "meteor_cap": 18,
	},
	{
		"name": "Outer Rim Patrol", "theme": 1, "duration": 34.0,
		"mix": {"simple": 0.6, "weaver": 0.4}, "spawn_interval": 1.1, "meteor_cap": 14,
	},
	{
		"name": "Stone Rain", "theme": 2, "duration": 38.0,
		"mix": {"simple": 0.55, "weaver": 0.2, "tank": 0.25},
		"spawn_interval": 1.2, "meteor_cap": 34,
	},
	{
		"name": "Storm Front", "theme": 3, "duration": 40.0,
		"mix": {"simple": 0.4, "weaver": 0.4, "tank": 0.2},
		"spawn_interval": 1.05, "meteor_cap": 22,
	},
	{
		"name": "Giant's Court", "theme": 4, "duration": 44.0,
		"mix": {"simple": 0.35, "weaver": 0.3, "tank": 0.35},
		"spawn_interval": 1.15, "meteor_cap": 28,
	},
]

@export var background_path: NodePath = NodePath("../background")
@export var enemy_manager_path: NodePath = NodePath("../enemy_manager")
@export var meteor_manager_path: NodePath = NodePath("../meteor_manager")
@export var hud_path: NodePath = NodePath("../hud")

var current_wave := -1
## Effective (clamped) values handed to the managers for the live wave. The W6
## gate asserts these, not the raw table.
var current_spawn_interval := BASELINE_SPAWN_INTERVAL
var current_meteor_cap := BASELINE_METEOR_CAP
var waves_advanced := 0

var _bg: Node = null
var _em: Node = null
var _mm: Node = null
var _hud: Node = null
var _t := 0.0

## Raiden rebuild: campaign mode (LevelRunner) replaces the endless wave
## director. GameManager flips this off when a campaign level starts; the
## endless path (and the W6 tests that drive it directly) keeps it on.
var enabled := true

func _ready() -> void:
	add_to_group("restartable")
	_bg = get_node_or_null(background_path)
	_em = get_node_or_null(enemy_manager_path)
	_mm = get_node_or_null(meteor_manager_path)
	_hud = get_node_or_null(hud_path)
	if enabled:
		goto_wave(0)

func wave_defs() -> Array:
	return WAVES

func wave_count() -> int:
	return WAVES.size()

func current_wave_name() -> String:
	if current_wave < 0 or current_wave >= WAVES.size():
		return ""
	return String(WAVES[current_wave]["name"])

## Score for *finishing* the current wave. Awarded through the HUD's score
## column (announce_score), which is the one place a "+N" popup does not
## duplicate the world-space kill feedback -- see W6 review VISUAL F-09.
func wave_bonus() -> int:
	return 50 + 25 * clampi(current_wave, 0, WAVES.size() - 1)

func goto_wave(index: int, award_bonus: bool = false) -> void:
	var bonus := 0
	if award_bonus and current_wave >= 0:
		bonus = wave_bonus()
		waves_advanced += 1
	current_wave = posmod(index, WAVES.size())
	var wave: Dictionary = WAVES[current_wave]
	var theme_count: int = 1
	if _bg != null and _bg.has_method("theme_count"):
		theme_count = maxi(1, int(_bg.call("theme_count")))
	var theme := clampi(int(wave.get("theme", 0)), 0, theme_count - 1)
	current_spawn_interval = clampf(
		float(wave.get("spawn_interval", BASELINE_SPAWN_INTERVAL)),
		BASELINE_SPAWN_INTERVAL, 10.0)
	current_meteor_cap = clampi(
		int(wave.get("meteor_cap", 18)), 1, BASELINE_METEOR_CAP)
	var duration := clampf(float(wave.get("duration", 30.0)), 1.0, 600.0)
	var mix: Dictionary = wave.get("mix", {})

	if _bg != null and _bg.has_method("apply_theme"):
		_bg.apply_theme(theme)
	# Audio layer only: switch the BGM track to match the wave theme
	# (main_music autoload, no-op in headless). Gameplay untouched.
	var mm := get_node_or_null("/root/main_music")
	if mm != null and mm.has_method("play_for_theme"):
		mm.call("play_for_theme", theme)
	if _em != null:
		if _em.has_method("set_mix"):
			_em.call("set_mix", mix)
		if _em.has_method("set_spawn_interval"):
			_em.call("set_spawn_interval", current_spawn_interval)
	if _mm != null:
		_mm.set("max_meteors", current_meteor_cap)
	if _hud != null and _hud.has_method("show_wave"):
		_hud.call("show_wave", String(wave["name"]))
	_t = 0.0
	if bonus > 0:
		_award_bonus(bonus)

func _award_bonus(amount: int) -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p != null and p.has_method("add_score"):
		p.call("add_score", amount)
	if _hud != null and _hud.has_method("announce_score"):
		_hud.call("announce_score", amount)

func _physics_process(delta: float) -> void:
	if not enabled:
		return
	_t += delta
	var duration := clampf(float(WAVES[current_wave].get("duration", 30.0)), 1.0, 600.0)
	if _t >= duration:
		goto_wave(current_wave + 1, true)

#GROUP restartable
func restart() -> void:
	waves_advanced = 0
	goto_wave(0)
