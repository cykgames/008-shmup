extends Node
## TEMP audio-ownership probe v2 (untracked). State machine:
##   RUN (62s scripted) -> STOP (stop crash/no_energy, wait N frames) ->
##   REDUMP (are they still playing?) -> QUIT (observe resource count).
## Goal: determine whether stop() releases the leaked AudioStreamPlayback under
## the headless/dummy driver, and whether a server flush is needed.

const DURATION := 62.0
const RUN_SEED := 20261216
const WAIT_FRAMES := 120

var _main: Node
var _player: Node
var _gm: Node
var _t := 0.0
var _deaths := 0
var _phase := "run"
var _wait := 0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(RUN_SEED)
	_main = load("res://Scenes/main.tscn").instantiate()
	add_child(_main)
	_player = _main.get_node("player")
	_gm = _main.get_node("game_manager")
	print("PROBE_START duration=", DURATION, " seed=", RUN_SEED)

func _physics_process(delta):
	match _phase:
		"run":
			_t += delta
			_player.move_input = Vector2(sin(_t * 0.9), sin(_t * 0.45) * 0.8)
			if _gm.is_game_over:
				_deaths += 1
				var go = _main.get_node_or_null("game_over")
				if go != null:
					go.queue_free()
				get_tree().call_group("restartable", "restart")
				_gm.restart()
			if _t >= DURATION:
				_phase = "stop"
				_wait = 0
				_do_stop()
		"stop":
			_wait += 1
			if _wait >= WAIT_FRAMES:
				_phase = "redump"
				_redump()
				_phase = "quit"
				get_tree().quit(0)

func _find_player(node_path: String) -> Node:
	return get_tree().root.get_node_or_null(node_path)

func _do_stop():
	print("===PHASE stop===")
	# With the Player.gd one-shot auto-stop fix in place, crash/no_energy are
	# already stopped by their deferred timers during the run. Do NOT stop them
	# here -- just dump the playing state to confirm the fix released them.
	_dump("AFTER_RUN_AUTOSTOP")

func _redump():
	print("===PHASE redump===")
	_dump("AFTER_STOP_WAITED")

func _dump(tag):
	print("===AUDIO_DUMP ", tag, "===")
	for type in ["AudioStreamPlayer", "AudioStreamPlayer2D"]:
		for p in get_tree().root.find_children("*", type, true, false):
			var sname := "<null>"
			var stream = p.get("stream")
			if stream != null:
				sname = stream.resource_path
			print("PLAYER path=", p.get_path(), " type=", type, " stream=", sname,
				" playing=", p.get("playing"))

func _finish():
	pass