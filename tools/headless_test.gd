extends Node
## Headless smoke driver (008-shmup). Loads the real game scene, steers the
## player with a scripted analog pattern (autofire + auto-aim are always on),
## runs DURATION seconds of game time, auto-restarts on death, then asserts
## score > 0. Exit code 0 = PASS, 1 = FAIL.
## Run via tools/run_smoke.py (captures build/headless.log), or directly:
##   godot --headless --path . res://tools/headless_test.tscn --fixed-fps 60

const DURATION := 62.0

var _main: Node
var _player: Node
var _gm: Node
var _t := 0.0
var _deaths := 0
var _done := false

func _ready():
	_main = load("res://Scenes/main.tscn").instantiate()
	add_child(_main)
	_player = _main.get_node("player")
	_gm = _main.get_node("game_manager")
	print("SMOKE_START duration=", DURATION)

func _physics_process(delta):
	if _done:
		return
	_t += delta
	# Scripted analog movement: slow figure-eight around the spawn point,
	# exercising both joystick axes while autofire/auto-aim do the rest.
	_player.move_input = Vector2(sin(_t * 0.9), sin(_t * 0.45) * 0.8)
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
	var ok: bool = score > 0
	print("SMOKE_RESULT score=", score, " health=", _player.health,
		" energy=", _player.energy, " deaths=", _deaths,
		" pos=", _player.position, " verdict=", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)