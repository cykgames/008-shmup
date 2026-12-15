extends CanvasLayer
## Shmup HUD: keeps the base health/energy bars + score label (wired to the
## Player signals in main.tscn) and adds the 002-obby touch layer: anchored
## left joystick (finger tracked anywhere via _unhandled_input), a pause
## button, and a red death flash. Feeds player.move_input every frame.
##
## W6 polish adds: numeric hull/energy read-outs next to the bars (the bars
## alone are unreadable at 1.8x zoom), a wave banner driven by WaveDirector,
## and a fixed-size pool of floating "+N" score popups -- the popup pool is
## recycled round-robin with tweens, so a scoring streak allocates nothing.

var health
var energy
var score

var _joy: Joystick
var _pause_button: Button
var _flash: ColorRect
var _health_label: Label
var _energy_label: Label
var _wave_banner: Label
var _wave_tween: Tween
var _popups: Array[Label] = []
var _popup_tweens: Array = []
var _popup_next := 0

## Fixed popup pool size -- score_popup_pool_size() is asserted by the W6 test.
const SCORE_POPUP_COUNT := 8

@onready var player = get_parent().get_node("player")

func _ready():
	# Keep running while the tree is paused so the death flash tween plays
	# and the pause button can toggle the pause menu back off.
	process_mode = Node.PROCESS_MODE_ALWAYS
	health = find_child("health")
	energy = find_child("energy")
	score = find_child("score")
	_health_label = find_child("health_label") as Label
	_energy_label = find_child("energy_label") as Label
	_wave_banner = find_child("wave_banner") as Label
	_build_touch_ui()
	_build_score_popups()
	set_health(health.value)
	set_energy(energy.value)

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

## Pre-built floating score labels. Created once at HUD build time and reused
## round-robin; nothing in the scoring path allocates after this.
func _build_score_popups():
	var font := load("res://Fonts/Comfortaa-Bold.ttf")
	for _i in SCORE_POPUP_COUNT:
		var lbl := Label.new()
		lbl.add_theme_font_override("font", font)
		lbl.add_theme_font_size_override("font_size", 22)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
		lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1, 0.85))
		lbl.add_theme_constant_override("outline_size", 6)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.visible = false
		lbl.z_index = 12
		add_child(lbl)
		_popups.append(lbl)
		_popup_tweens.append(null)

func _process(_delta):
	if player != null and is_instance_valid(player):
		player.move_input = _joy.output
	# W6 review CODE LOW-3: a "HUDREPORT" debug print used to run here every 600
	# frames and dereferenced player.score/health/energy/position *outside* the
	# is_instance_valid() guard above, so a freed player errored on it. Debug
	# telemetry belongs in the harness (tools/headless_test.gd), not in shipped
	# gameplay code.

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
	if _health_label != null:
		var low: bool = value <= 30.0
		_health_label.text = "HULL " + str(int(value))
		_health_label.modulate = Color(1.0, 0.42, 0.36) if low else Color(1, 1, 1)
		health.modulate = Color(1.0, 0.62, 0.55) if low else Color(1, 1, 1)

func get_health():
	return health.value

func set_energy(value):
	energy.value = value
	if _energy_label != null:
		var dry: bool = value <= 20.0
		_energy_label.text = "ENERGY " + str(int(value))
		_energy_label.modulate = Color(1.0, 0.72, 0.30) if dry else Color(0.85, 0.95, 1.0)
		energy.modulate = Color(1.0, 0.80, 0.40) if dry else Color(1, 1, 1)

func get_energy():
	return energy.value

func set_score(value):
	# W6 review VISUAL F-09: this used to call pop_score() on every gain, so one
	# kill produced three simultaneous readouts -- the world-space "+10P" popup
	# at the wreck (Enemy.gd / Meteor.gd, the base game's feedback), a second
	# "+10" floating under the score label, and the label itself ticking. The
	# HUD popup is now reserved for run-level events (wave bonuses, announced by
	# WaveDirector via announce_score); kill feedback stays in the world.
	score.text = str(value)

## Run-level score event: floats "+N" under the score column. Deliberately not
## wired to set_score() -- see the note above.
func announce_score(amount: int) -> void:
	if amount > 0:
		pop_score(amount)

func get_score():
	return int(score.text)

## Wave banner announced by WaveDirector on every theme/mix change.
func show_wave(title: String) -> void:
	if _wave_banner == null:
		return
	_wave_banner.text = title
	_wave_banner.visible = true
	_wave_banner.modulate.a = 0.0
	if _wave_tween != null and _wave_tween.is_valid():
		_wave_tween.kill()
	_wave_tween = create_tween()
	_wave_tween.tween_property(_wave_banner, "modulate:a", 1.0, 0.45)
	_wave_tween.tween_interval(1.6)
	_wave_tween.tween_property(_wave_banner, "modulate:a", 0.0, 0.8)

## Reuse one of the pre-built popup labels (round-robin) and animate it.
func pop_score(amount: int) -> void:
	if _popups.is_empty():
		return
	var idx := _popup_next % _popups.size()
	_popup_next += 1
	var lbl := _popups[idx]
	var old: Tween = _popup_tweens[idx]
	if old != null and old.is_valid():
		old.kill()
	var anchor := Vector2(24.0, 150.0)
	if score != null:
		var rect: Rect2 = score.get_global_rect()
		anchor = Vector2(rect.position.x, rect.end.y + 26.0)
	lbl.text = "+" + str(amount)
	# Jitter only to the right: the score column starts at the right edge of the
	# bar column, and the previous -40..60 range pushed popups on top of the
	# hull/energy bars at z_index 12 (W6 review VISUAL F-09).
	lbl.position = anchor + Vector2(randf_range(0.0, 60.0), randf_range(0.0, 34.0))
	lbl.modulate.a = 1.0
	lbl.visible = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 56.0, 0.9)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.9).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void: lbl.visible = false)
	_popup_tweens[idx] = tw

## Number of score popups currently on screen. Test-support accessor: the W6
## gate uses it to prove a plain score change no longer spawns a third "+N"
## readout on top of the world-space kill popup (W6 review VISUAL F-09).
func active_popups() -> int:
	var n := 0
	for lbl in _popups:
		if lbl != null and lbl.visible:
			n += 1
	return n

func score_popup_pool_size() -> int:
	return _popups.size()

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
