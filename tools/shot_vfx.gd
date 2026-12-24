extends Node
## Rendered visual proof for the VFX pass (008-shmup).
##
## Boots the real gameplay scene (res://Scenes/main.tscn), drives the HUD's
## virtual joystick so the ship thrusts (thruster glow reads), lets the run go
## a few seconds so bullets / muzzle flashes / sparks / explosions are on
## screen, then saves one frame to build/vfx_shot.png and quits.
##
## Run (windowed, NOT headless):
##   godot --path . res://tools/shot_vfx.tscn [-- build/vfx_shot.png]

var _main: Node
var _f := 0
var _out := "build/vfx_shot.png"

func _ready() -> void:
	AudioServer.set_bus_mute(0, true)
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = String(args[0])
	get_window().size = Vector2i(540, 960)
	seed(20261216)
	_main = load("res://Scenes/main.tscn").instantiate()
	add_child(_main)

func _process(_d: float) -> void:
	_f += 1
	# Drive the HUD joystick so the player thrusts. The HUD copies _joy.output
	# into player.move_input every frame; this node processes before the HUD,
	# and the joystick skips its spring-back while `active`, so writing the
	# output here steers the ship without touching any gameplay code.
	var hud := _main.get_node_or_null("hud")
	if hud != null:
		var joy = hud.get("_joy")
		if joy != null:
			joy.active = true
			joy._knob = Vector2(sin(_f * 0.02) * 70.0, cos(_f * 0.013) * 45.0)
			joy.output = Vector2(sin(_f * 0.02) * 0.62, cos(_f * 0.013) * 0.4)
	if _f == 240:
		var img := get_viewport().get_texture().get_image()
		img.save_png(_out)
		print("VFX_SHOT_SAVED ", _out)
		get_tree().quit(0)