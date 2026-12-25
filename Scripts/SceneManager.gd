extends Node

enum SCENE {MAIN_MENU, MAIN}

#SCENES
const main_menu_scene = preload("res://Scenes/gui/main_menu.tscn")
const main_scene = preload("res://Scenes/main.tscn")

var current_scene = SCENE.MAIN_MENU

## Raiden rebuild: campaign level chosen in the level-select menu; GameManager
## reads this when main.tscn boots.
var next_level := 1

func change_to_scene(scene):
	var _result
	match scene:
		SCENE.MAIN:
			_result = get_tree().change_scene_to_packed(main_scene)
		SCENE.MAIN_MENU:
			_result = get_tree().change_scene_to_packed(main_menu_scene)
