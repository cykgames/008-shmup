extends CanvasLayer
## Shmup HUD: keeps the base health/energy bars + score label (wired to the
## Player signals in main.tscn) and adds the 002-obby touch layer: anchored
## left joystick (finger tracked anywhere via _unhandled_input), a pause
## button, and a red death flash. Feeds player.move_input every frame.

var health
var energy
var score

var _joy: Joystick
var _pause_button: Button
var _flash: ColorRect
var _tick := 0

@onready var player = get_parent().get_node("player")

func _ready():
	# Keep running while the tree is paused so the death flash tween plays
	# and the pause button can toggle the pause menu back off.
	process_mode = Node.PROCESS_MODE_ALWAYS
	health = find_child("health")
	energy = find_child("energy")
	score = find_child("score")
	_build_touch_ui()

func _build_touch_ui():
	# Anchored joystick (bottom-left), identical footprint to 002-obby.
	_joy = Joystick.new()
	_joy.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy.offset_left = 0.0
	_joy.offset_right = 600.0
	_joy.offset_top = -480.0
	_joy.offset_bottom = 0.0
	_joy.home_center = Vector2(190, 250)
	add_child(_joy)

	_pause_button = Button.new()
	_pause_button.text = "II"
	_pause_button.add_theme_font_size_override("font_size", 36)
	# >=120px tall on a 1080-wide screen (1.5x stretch of the 720px viewport).
	_pause_button.custom_minimum_size = Vector2(96, 88)
	_pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_button.offset_left = -108.0
	_pause_button.offset_right = -12.0
	_pause_button.offset_top = 8.0
	_pause_button.offset_bottom = 96.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.10, 0.16, 0.82)
	sb.border_color = Color(0.85, 0.92, 1.0, 0.5)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	_pause_button.add_theme_stylebox_override("normal", sb)
	_pause_button.pressed.connect(_on_pause_pressed)
	add_child(_pause_button)

	_flash = ColorRect.new()
	_flash.color = Color(1, 0.1, 0.1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)

func _process(_delta):
	if player != null and is_instance_valid(player):
		player.move_input = _joy.output
	_tick += 1
	if DisplayServer.get_name() == "headless" and _tick % 600 == 0:
		print("HUDREPORT score=", player.score, " health=", player.health,
			" energy=", player.energy, " pos=", player.position)

## Joystick touch routing (002-obby proven): the disc is MOUSE_FILTER_IGNORE,
## the finger is tracked ANYWHERE on screen. emulate_touch_from_mouse makes
## this work on desktop too.
func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	var touch := event as InputEventScreenTouch
	if touch != null:
		var lp := _joy.get_global_transform_with_canvas().affine_inverse() * touch.position
		if touch.pressed:
			if _joy.touch_index() == -1 and _joy.can_activate(lp):
				_joy.press_at(lp, touch.index)
		elif touch.index == _joy.touch_index():
			_joy.release_touch()
		return
	var drag := event as InputEventScreenDrag
	if drag != null and drag.index == _joy.touch_index():
		var lp := _joy.get_global_transform_with_canvas().affine_inverse() * drag.position
		_joy.drag_to(lp)

func _on_pause_pressed():
	get_parent().get_node("game_manager").toggle_pause()

func set_health(value):
	health.value = value

func get_health():
	return health.value

func set_energy(value):
	energy.value = value

func get_energy():
	return energy.value

func set_score(value):
	score.text = str(value)

func get_score():
	return int(score.text)

func _on_player_health_changed(h):
	set_health(h)

func _on_player_energy_changed(e):
	set_energy(e)

func _on_player_score_changed(s):
	set_score(s)

func _on_player_death(_final_score):
	_joy.force_release()
	_flash.color = Color(1, 0.1, 0.1, 0.5)
	var tw = create_tween()
	tw.tween_property(_flash, "color:a", 0.0, 0.6)