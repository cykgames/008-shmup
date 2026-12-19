extends CanvasLayer
## Main menu (008-shmup). W6 polish: the menu now runs the same layered
## BackgroundDirector as gameplay (its own theme, so the menu is a different
## backdrop, not the gameplay one tinted), shows the stored best score, and
## states the one-line control scheme.

@export var menu_theme: int = 1

var menu
var settings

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
	SceneManager.change_to_scene(SceneManager.SCENE.MAIN)

func _on_settings_pressed():
	menu.hide()
	settings.show()

func _on_quit_pressed():
	get_tree().quit()

func back():
	menu.show()
	settings.hide()
