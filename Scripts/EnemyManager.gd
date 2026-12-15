extends Node
## Enemy spawner (008-shmup). W6 turned the single SIMPLE type into a weighted
## mix driven by WaveDirector: each wave supplies {type: weight} and a spawn
## interval. Only the *composition* changes -- the interval floor is the
## baseline 1.0 s, so no wave demands faster reactions than the original game.

enum ENEMY_TYPE {SIMPLE, WEAVER, TANK}

const KEY_BY_TYPE := {
	ENEMY_TYPE.SIMPLE: "enemy_simple",
	ENEMY_TYPE.WEAVER: "enemy_weaver",
	ENEMY_TYPE.TANK: "enemy_tank",
}

@export var simple_enemy: PackedScene
@export var weaver_enemy: PackedScene
@export var tank_enemy: PackedScene

var player: Node = null

var _mix: Dictionary = {"simple": 1.0}

func _ready():
	player = get_parent().find_child("player")

## Structural introspection used by the W6 test: which enemy bodies actually
## exist (non-null scenes) and which movement families they implement.
func enemy_scene_list() -> Array:
	var list: Array = []
	if simple_enemy != null:
		list.append(simple_enemy)
	if weaver_enemy != null:
		list.append(weaver_enemy)
	if tank_enemy != null:
		list.append(tank_enemy)
	return list

func move_patterns() -> Array:
	var patterns: Array = []
	for scene in enemy_scene_list():
		var state := (scene as PackedScene).get_state()
		# Index 0 is always the packed root node, whatever the derived scene
		# renamed it to.
		patterns.append(state.get_node_property(0, &"move_pattern"))
	return patterns

func set_mix(mix: Dictionary) -> void:
	if not mix.is_empty():
		_mix = mix.duplicate()

func set_spawn_interval(wait_time: float) -> void:
	$spawn_timer.wait_time = maxf(1.0, wait_time)

func _on_spawn_timer_timeout():
	spawn_enemy(_pick_type())

func _pick_type() -> int:
	var total := 0.0
	for name in _mix.keys():
		total += maxf(0.0, float(_mix[name]))
	if total <= 0.0:
		return ENEMY_TYPE.SIMPLE
	var roll := randf() * total
	for name in _mix.keys():
		roll -= maxf(0.0, float(_mix[name]))
		if roll <= 0.0:
			return _type_from_name(String(name))
	return ENEMY_TYPE.SIMPLE

func _type_from_name(name: String) -> int:
	match name:
		"weaver":
			return ENEMY_TYPE.WEAVER
		"tank":
			return ENEMY_TYPE.TANK
		_:
			return ENEMY_TYPE.SIMPLE

func spawn_enemy(type):
	var scene := _scene_for(type)
	if scene == null:
		return
	var new_enemy := PoolUtil.spawn(self, String(KEY_BY_TYPE[type]), scene)
	if new_enemy == null:
		return
	new_enemy.call("setup", player.position)

func _scene_for(type) -> PackedScene:
	match type:
		ENEMY_TYPE.WEAVER:
			return weaver_enemy
		ENEMY_TYPE.TANK:
			return tank_enemy
		_:
			return simple_enemy

#GROUP restartable
func restart():
	for e in get_tree().get_nodes_in_group("enemies"):
		PoolUtil.despawn(e)
	_mix = {"simple": 1.0}
