extends CanvasLayer
## Main menu (008-shmup). W6 polish: the menu now runs the same layered
## BackgroundDirector as gameplay (its own theme, so the menu is a different
## backdrop, not the gameplay one tinted), shows the stored best score, and
## states the one-line control scheme.

@export var menu_theme: int = 1

var menu
var settings
var _level_select: Node = null

func _ready():
	menu = $menu
	settings = $settings_sub
	var bg := get_node_or_null("back/background")
	if bg != null and bg.has_method("apply_theme"):
		bg.call("apply_theme", menu_theme)
	# Audio layer only: returning to the menu restores the menu track.
	var mm := get_node_or_null("/root/main_music")
	if mm != null and mm.has_method("play_menu"):
		mm.call("play_menu")
	var best := find_child("best_score")
	if best != null:
		best.text = "Best: " + str(BestScore.read())
	# Headless smoke runs go straight into gameplay (no tap available).
	if DisplayServer.get_name() == "headless":
		SceneManager.change_to_scene.call_deferred(SceneManager.SCENE.MAIN)

func _on_play_pressed():
	# Raiden rebuild: Play opens the 500-level campaign select instead of
	# dropping straight into the scene.
	_open_level_select()

func _open_level_select() -> void:
	if not ResourceLoader.exists("res://Scripts/gui/LevelSelect.gd"):
		SceneManager.change_to_scene(SceneManager.SCENE.MAIN)
		return
	if _level_select == null or not is_instance_valid(_level_select):
		_level_select = load("res://Scripts/gui/LevelSelect.gd").new()
		_level_select.name = "level_select"
		add_child(_level_select)
		if _level_select.has_signal("level_chosen"):
			_level_select.connect("level_chosen", _on_level_chosen)
		if _level_select.has_signal("back_pressed"):
			_level_select.connect("back_pressed", _on_level_select_back)
	menu.hide()
	_level_select.show()

func _on_level_select_back() -> void:
	if _level_select != null and is_instance_valid(_level_select):
		_level_select.queue_free()
	_level_select = null
	menu.show()

func _on_level_chosen(level: int) -> void:
	SceneManager.next_level = clampi(level, 1, 500)
	SceneManager.change_to_scene(SceneManager.SCENE.MAIN)

func _on_settings_pressed():
	menu.hide()
	settings.show()

func _on_quit_pressed():
	get_tree().quit()

func back():
	menu.show()
	settings.hide()
