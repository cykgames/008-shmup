extends CanvasLayer

var menu
var settings

func _ready():
	menu = $menu
	settings = $settings_sub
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
