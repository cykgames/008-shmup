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

## Raiden rebuild HUD: lives, weapon/power read-out, bomb button, boss bar,
## level badge. All built in code (same pattern as the touch UI) so no .tscn
## surgery is needed.
var _lives_label: Label
var _weapon_label: Label
var _level_label: Label
var _bomb_button: Button
var _boss_bar: ProgressBar
var _boss_name: Label
var _boss_box: Control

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
	_build_raiden_ui()
	set_health(health.value)
	set_energy(energy.value)

## Raiden rebuild HUD widgets (code-built, touch-friendly).
func _build_raiden_ui():
	var font: Font = load("res://Fonts/Comfortaa-Bold.ttf")

	# Lives: under the score column (top-right).
	_lives_label = Label.new()
	_lives_label.add_theme_font_override("font", font)
	_lives_label.add_theme_font_size_override("font_size", 26)
	_lives_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.85))
	_lives_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1, 0.85))
	_lives_label.add_theme_constant_override("outline_size", 6)
	_lives_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lives_label.text = "LIVES 3"
	_lives_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_lives_label.offset_left = -260.0
	_lives_label.offset_right = -24.0
	_lives_label.offset_top = 96.0
	_lives_label.offset_bottom = 132.0
	_lives_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_lives_label)

	# Level badge: top-center.
	_level_label = Label.new()
	_level_label.add_theme_font_override("font", font)
	_level_label.add_theme_font_size_override("font_size", 24)
	_level_label.add_theme_color_override("font_color", Color(0.8, 0.95, 1.0))
	_level_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1, 0.85))
	_level_label.add_theme_constant_override("outline_size", 6)
	_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_label.text = ""
	_level_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_level_label.offset_left = -120.0
	_level_label.offset_right = 120.0
	_level_label.offset_top = 12.0
	_level_label.offset_bottom = 46.0
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_level_label)

	# Weapon + power pips: left edge, below the hull bars.
	_weapon_label = Label.new()
	_weapon_label.add_theme_font_override("font", font)
	_weapon_label.add_theme_font_size_override("font_size", 22)
	_weapon_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	_weapon_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1, 0.85))
	_weapon_label.add_theme_constant_override("outline_size", 6)
	_weapon_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_label.text = ""
	_weapon_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_weapon_label.offset_left = 24.0
	_weapon_label.offset_right = 360.0
	_weapon_label.offset_top = 150.0
	_weapon_label.offset_bottom = 184.0
	add_child(_weapon_label)

	# Bomb button: bottom-right, big touch target.
	_bomb_button = Button.new()
	_bomb_button.add_theme_font_override("font", font)
	_bomb_button.add_theme_font_size_override("font_size", 24)
	_bomb_button.text = "BOMB\n3"
	_bomb_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_bomb_button.offset_left = -190.0
	_bomb_button.offset_right = -30.0
	_bomb_button.offset_top = -210.0
	_bomb_button.offset_bottom = -70.0
	_bomb_button.pressed.connect(_on_bomb_pressed)
	add_child(_bomb_button)

	# Boss bar: top-center under the level badge, hidden until a boss spawns.
	_boss_box = Control.new()
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_box.offset_left = -260.0
	_boss_box.offset_right = 260.0
	_boss_box.offset_top = 52.0
	_boss_box.offset_bottom = 110.0
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.visible = false
	add_child(_boss_box)

	_boss_name = Label.new()
	_boss_name.add_theme_font_override("font", font)
	_boss_name.add_theme_font_size_override("font_size", 20)
	_boss_name.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45))
	_boss_name.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1, 0.85))
	_boss_name.add_theme_constant_override("outline_size", 5)
	_boss_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_name.offset_left = 0.0
	_boss_name.offset_right = 520.0
	_boss_name.offset_top = 0.0
	_boss_name.offset_bottom = 28.0
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_box.add_child(_boss_name)

	_boss_bar = ProgressBar.new()
	_boss_bar.min_value = 0.0
	_boss_bar.max_value = 1.0
	_boss_bar.value = 1.0
	_boss_bar.show_percentage = false
	_boss_bar.offset_left = 10.0
	_boss_bar.offset_right = 510.0
	_boss_bar.offset_top = 30.0
	_boss_bar.offset_bottom = 52.0
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.add_child(_boss_bar)

func set_lives(n: int) -> void:
	if _lives_label != null:
		_lives_label.text = "LIVES " + str(n)

func set_weapon(id: String, power: int) -> void:
	if _weapon_label == null:
		return
	var pips := ""
	for i in range(power):
		pips += "|"
	_weapon_label.text = id.to_upper() + " " + pips

func set_bombs(n: int) -> void:
	if _bomb_button != null:
		_bomb_button.text = "BOMB\n" + str(n)

func show_level(n: int) -> void:
	if _level_label != null:
		_level_label.text = "LV " + str(n)

func show_boss(boss_name: String) -> void:
	if _boss_box == null:
		return
	_boss_name.text = boss_name.to_upper()
	_boss_bar.value = 1.0
	_boss_box.visible = true

func set_boss_hp(cur: float, max_hp: float) -> void:
	if _boss_bar == null:
		return
	_boss_bar.max_value = maxf(max_hp, 1.0)
	_boss_bar.value = cur

func hide_boss() -> void:
	if _boss_box != null:
		_boss_box.visible = false

func _on_bomb_pressed() -> void:
	if player != null and is_instance_valid(player) and player.has_method("use_bomb"):
		if player.call("use_bomb"):
			set_bombs(int(player.weapons.bombs) if player.weapons != null else 0)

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
