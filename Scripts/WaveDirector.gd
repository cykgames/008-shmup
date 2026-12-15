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

class_name WaveDirector

const WAVES: Array = [
	{
		"name": "First Contact", "theme": 0, "duration": 30.0,
		"mix": {"simple": 1.0}, "spawn_interval": 1.0, "meteor_cap": 18,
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

var _bg: Node = null
var _em: Node = null
var _mm: Node = null
var _hud: Node = null
var _t := 0.0

func _ready() -> void:
	add_to_group("restartable")
	_bg = get_node_or_null(background_path)
	_em = get_node_or_null(enemy_manager_path)
	_mm = get_node_or_null(meteor_manager_path)
	_hud = get_node_or_null(hud_path)
	goto_wave(0)

func wave_defs() -> Array:
	return WAVES

func wave_count() -> int:
	return WAVES.size()

func current_wave_name() -> String:
	if current_wave < 0 or current_wave >= WAVES.size():
		return ""
	return String(WAVES[current_wave]["name"])

func goto_wave(index: int) -> void:
	current_wave = posmod(index, WAVES.size())
	var wave: Dictionary = WAVES[current_wave]
	if _bg != null and _bg.has_method("apply_theme"):
		_bg.apply_theme(int(wave["theme"]))
	if _em != null:
		if _em.has_method("set_mix"):
			_em.call("set_mix", wave["mix"])
		if _em.has_method("set_spawn_interval"):
			_em.call("set_spawn_interval", float(wave["spawn_interval"]))
	if _mm != null and "meteor_cap" in wave:
		_mm.set("max_meteors", int(wave["meteor_cap"]))
	if _hud != null and _hud.has_method("show_wave"):
		_hud.call("show_wave", String(wave["name"]))
	_t = 0.0

func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= float(WAVES[current_wave]["duration"]):
		goto_wave(current_wave + 1)

#GROUP restartable
func restart() -> void:
	goto_wave(0)
