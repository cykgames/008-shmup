extends Node
## Variety preview tool: boots the real gameplay scene for a list of campaign
## levels and saves one frame per level to build/variety/level_XXX.png.
##
## Run (windowed, NOT headless):
##   godot --path . res://tools/shot_variety.tscn
## Optional user args: -- <level> <level> ... (defaults to a 12-level tour).

const DEFAULT_LEVELS := [1, 15, 33, 61, 121, 161, 215, 265, 321, 365, 415, 470]
const SETTLE_FRAMES := 170
const OUT_DIR := "build/variety"

var _levels: Array = []
var _idx := -1
var _main: Node
var _f := 0
var _waiting := false

func _ready() -> void:
	AudioServer.set_bus_mute(0, true)
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		for a in args:
			_levels.append(int(String(a)))
	else:
		_levels = DEFAULT_LEVELS.duplicate()
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	get_window().size = Vector2i(540, 960)
	seed(20261216)
	_next_level()

func _next_level() -> void:
	if _main != null and is_instance_valid(_main):
		_main.queue_free()
		_main = null
	_idx += 1
	if _idx >= _levels.size():
		print("VARIETY_SHOTS_DONE n=", _levels.size())
		get_tree().quit(0)
		return
	var lv := int(_levels[_idx])
	SceneManager.next_level = lv
	_main = load("res://Scenes/main.tscn").instantiate()
	add_child(_main)
	_f = 0
	_waiting = true

func _process(_d: float) -> void:
	if not _waiting:
		return
	_f += 1
	# Steer the ship a little so it is not parked at the bottom edge.
	if _main != null:
		var hud := _main.get_node_or_null("hud")
		if hud != null:
			var joy = hud.get("_joy")
			if joy != null:
				joy.active = true
				joy._knob = Vector2(sin(_f * 0.03) * 60.0, -30.0)
				joy.output = Vector2(sin(_f * 0.03) * 0.5, -0.25)
	if _f >= SETTLE_FRAMES:
		_waiting = false
		var lv := int(_levels[_idx])
		var img := get_viewport().get_texture().get_image()
		var path := "%s/level_%03d.png" % [OUT_DIR, lv]
		img.save_png(path)
		var runner := _main.get_node_or_null("level_runner")
		var info := ""
		if runner != null:
			var cfg: Dictionary = runner.get("_config")
			info = " scene=%s scene_name=%s modifier=%s set_pieces=%s" % [
				str(cfg.get("scene", "")), str(cfg.get("scene_name", "")),
				str(cfg.get("modifier", "")), str(cfg.get("set_pieces", []))]
		print("VARIETY_SHOT level=", lv, " path=", path, info)
		_next_level()
