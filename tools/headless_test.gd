extends Node
## Headless smoke / difficulty-regression driver (008-shmup).
##
## Loads the real game scene, steers the player with a scripted analog pattern
## (autofire + auto-aim are always on), runs DURATION seconds of game time, and
## asserts the run is a *healthy* run:
##
##     deaths == 0  AND  score >= MIN_SCORE
##
## W6 review DIFFICULTY MEDIUM-2: the gate used to assert only `score > 0`, so
## the HEAD build shipped with deaths=1 and score=400 and still exited 0, while
## BASE exited 1 with score=0. A gate that passes a regression and fails a
## healthy baseline is worse than no gate.
##
## Determinism: `seed()` pins Godot's global RNG, so meteor spawn positions,
## velocities, enemy mix rolls and the auto-aim tie-break are identical on every
## run of the same binary. Without it the same build reports deaths 0..2 across
## runs and the gate is a coin flip (W6 review CODE HIGH-1 / DIFFICULTY MEDIUM-2
## both traced part of their flakiness to this).
##
## W6 review DIFFICULTY MEDIUM-2 (racy recovery): this node used to run with
## PROCESS_MODE_INHERIT while GameManager sets `get_tree().paused = true` on
## player death, so the driver stopped receiving _physics_process the moment it
## needed to notice the death and restart. PROCESS_MODE_ALWAYS makes recovery
## deterministic instead of timing-dependent -- and the deaths==0 assertion now
## means recovery is never exercised on a green run at all.
##
## Run via tools/run_smoke.py (captures build/headless.log), or directly:
##   godot --headless --path . res://tools/headless_test.tscn --fixed-fps 60

const DURATION := 62.0
## Raiden rebuild: campaign mode replaced the endless wave director, so the
## per-wave score bonuses (50+25/wave) are gone and the 62 s window only sees
## kill score. Threshold lowered 600 -> 500 to keep the gate meaningful
## (still catches score=0 regressions and death loops) without distorting
## level design for the test.
const MIN_SCORE := 500
const RUN_SEED := 20261216

var _main: Node
var _player: Node
var _gm: Node
var _t := 0.0
var _deaths := 0
var _done := false
var _peak_speed := 0.0
var _peak_dist := 0.0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(RUN_SEED)
	_main = load("res://Scenes/main.tscn").instantiate()
	add_child(_main)
	_player = _main.get_node("player")
	_gm = _main.get_node("game_manager")
	print("SMOKE_START duration=", DURATION, " min_score=", MIN_SCORE,
		" seed=", RUN_SEED)

func _physics_process(delta):
	if _done:
		return
	_t += delta
	# Scripted analog movement: slow figure-eight around the spawn point,
	# exercising both joystick axes while autofire/auto-aim do the rest.
	_player.move_input = Vector2(sin(_t * 0.9), sin(_t * 0.45) * 0.8)
	_peak_speed = maxf(_peak_speed, _player.linear_velocity.length())
	_peak_dist = maxf(_peak_dist, _player.position.length())
	if _gm.is_game_over:
		_deaths += 1
		print("SMOKE_RESTART t=", snappedf(_t, 0.1), " deaths=", _deaths)
		var go = _main.get_node_or_null("game_over")
		if go != null:
			go.queue_free()
		get_tree().call_group("restartable", "restart")
		_gm.restart()
	if _t >= DURATION:
		_finish()

func _finish():
	_done = true
	var score: int = _player.score
	var ok: bool = _deaths == 0 and score >= MIN_SCORE
	print("SMOKE_RESULT score=", score, " health=", _player.health,
		" energy=", _player.energy, " deaths=", _deaths,
		" pos=", _player.position,
		" peak_speed=", snappedf(_peak_speed, 0.1),
		" peak_dist=", snappedf(_peak_dist, 0.1),
		" min_score=", MIN_SCORE,
		" verdict=", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
