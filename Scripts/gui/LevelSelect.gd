extends CanvasLayer
class_name LevelSelect
## Level select (008-shmup raiden rebuild). Built entirely in code in
## _ready() so the .tscn stays a bare CanvasLayer with this script.
## Layout follows docs/design/levels.md section 7 and the rebuild contract:
## chapter pager (10 chapters, prev/next + chapter name), 5x10 grid of
## level buttons, cell states locked / unlocked / cleared / current.
## Design viewport is 720x1280 (project.godot); cells are 128x128 px,
## above the 88 px touch minimum. Headless-safe: no autoload access,
## progress read only through SaveData / LevelDefs preloads.

signal level_chosen(level: int)
signal back_pressed

const SD = preload("res://Scripts/levels/SaveData.gd")
const LD = preload("res://Scripts/levels/LevelDefs.gd")

const CHAPTER_COUNT := 10
const LEVELS_PER_CHAPTER := 50
const COLUMNS := 5
const CELL_SIZE := 128
const CELL_GAP := 8

var current_chapter := 1

var _grid: GridContainer = null
var _chapter_label: Label = null
var _info_label: Label = null
var _buttons: Dictionary = {}  # level (int) -> Button

func _ready() -> void:
	_build_ui()
	show_chapter(1)

func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.name = "root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var back_btn := Button.new()
	back_btn.name = "back"
	back_btn.text = "Back"
	back_btn.custom_minimum_size = Vector2(128, 88)
	back_btn.pressed.connect(_on_back_pressed)
	header.add_child(back_btn)

	var prev_btn := Button.new()
	prev_btn.name = "prev_chapter"
	prev_btn.text = "< Prev"
	prev_btn.custom_minimum_size = Vector2(128, 88)
	prev_btn.pressed.connect(func() -> void: show_chapter(current_chapter - 1))
	header.add_child(prev_btn)

	_chapter_label = Label.new()
	_chapter_label.name = "chapter_label"
	_chapter_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chapter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chapter_label.add_theme_font_size_override("font_size", 28)
	header.add_child(_chapter_label)

	var next_btn := Button.new()
	next_btn.name = "next_chapter"
	next_btn.text = "Next >"
	next_btn.custom_minimum_size = Vector2(128, 88)
	next_btn.pressed.connect(func() -> void: show_chapter(current_chapter + 1))
	header.add_child(next_btn)

	var scroll := ScrollContainer.new()
	scroll.name = "grid_scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	_grid = GridContainer.new()
	_grid.name = "grid"
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", CELL_GAP)
	_grid.add_theme_constant_override("v_separation", CELL_GAP)
	scroll.add_child(_grid)

	_info_label = Label.new()
	_info_label.name = "info"
	_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_label.add_theme_font_size_override("font_size", 20)
	root.add_child(_info_label)

func show_chapter(chapter: int) -> void:
	current_chapter = clampi(chapter, 1, CHAPTER_COUNT)
	_build_grid()

func _build_grid() -> void:
	if _grid == null:
		return
	for child in _grid.get_children():
		child.queue_free()
	_buttons.clear()
	var first := (current_chapter - 1) * LEVELS_PER_CHAPTER + 1
	var last := current_chapter * LEVELS_PER_CHAPTER
	for level in range(first, last + 1):
		var btn := _make_cell(level)
		_grid.add_child(btn)
		_buttons[level] = btn
	if _chapter_label != null:
		var chapter_name: String = LD.CHAPTER_NAMES[current_chapter - 1] if LD.CHAPTER_NAMES.size() >= CHAPTER_COUNT else "Chapter %d" % current_chapter
		_chapter_label.text = "Chapter %d: %s  (%d-%d)" % [current_chapter, chapter_name, first, last]
	if _info_label != null:
		_info_label.text = "Tap an unlocked level to play. Locked levels open when the previous level is cleared."

func _make_cell(level: int) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(CELL_SIZE, CELL_SIZE)
	btn.set_meta("level", level)
	var state := cell_state(level)
	btn.set_meta("state", state)
	btn.text = _cell_text(level, state)
	match state:
		"locked":
			btn.modulate = Color(1, 1, 1, 0.4)
			btn.disabled = false  # tap is handled: locked taps do nothing
		"current":
			btn.modulate = Color(1.2, 1.2, 1.0)
		"cleared":
			btn.modulate = Color(1.0, 1.0, 1.0)
		_:
			btn.modulate = Color(1.0, 1.0, 1.0)
	btn.pressed.connect(_on_level_pressed.bind(level))
	return btn

func _cell_text(level: int, state: String) -> String:
	var code := LD.sector_code(level)
	var lines: Array[String] = [code]
	if LD.is_boss_level(level):
		lines.append("BOSS")
	match state:
		"locked":
			lines.append("LOCKED")
		"cleared":
			var s := SD.stars(level)
			lines.append("Stars: %d/3" % s)
			var best := SD.best_score(level)
			if best > 0:
				lines.append("Best: %d" % best)
		"current":
			lines.append("NEXT")
			var best := SD.best_score(level)
			if best > 0:
				lines.append("Best: %d" % best)
		_:
			var best := SD.best_score(level)
			if best > 0:
				lines.append("Best: %d" % best)
	return "\n".join(lines)

func cell_state(level: int) -> String:
	# Cleared takes precedence: a cleared level stays cleared even if the
	# stored unlocked pointer is stale.
	if SD.stars(level) > 0 or SD.best_score(level) > 0:
		return "cleared"
	var unlocked := int(SD.load_save().get("unlocked", 1))
	if level == unlocked:
		return "current"
	if level < unlocked:
		return "unlocked"
	return "locked"

func get_cell_button(level: int) -> Button:
	return _buttons.get(level, null) as Button

func grid_button_count() -> int:
	return _buttons.size()

func _on_level_pressed(level: int) -> void:
	if cell_state(level) == "locked":
		if _info_label != null:
			_info_label.text = "Locked: clear %s first." % LD.sector_code(maxi(1, level - 1))
		return
	level_chosen.emit(level)
	queue_free()

func _on_back_pressed() -> void:
	back_pressed.emit()
