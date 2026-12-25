extends RefCounted
class_name EnemyRegistry
## Central id -> scene lookup for the ENM roster (docs/design/enemies.md):
## 14 grunts (3 existing + 11 new) + 10 chapter bosses = 24 ids. Scenes are
## preloaded as consts; scene_for() guards with ResourceLoader.exists so a
## missing scene returns null instead of crashing the spawner.

const SIMPLE_SCENE: PackedScene = preload("res://Scenes/enemies/simple_enemy.tscn")
const WEAVER_SCENE: PackedScene = preload("res://Scenes/enemies/weaver_enemy.tscn")
const TANK_SCENE: PackedScene = preload("res://Scenes/enemies/tank_enemy.tscn")
const DIVER_SCENE: PackedScene = preload("res://Scenes/enemies/diver.tscn")
const SNIPER_SCENE: PackedScene = preload("res://Scenes/enemies/sniper.tscn")
const KAMIKAZE_SCENE: PackedScene = preload("res://Scenes/enemies/kamikaze.tscn")
const ORBITER_SCENE: PackedScene = preload("res://Scenes/enemies/orbiter.tscn")
const SPLITTER_SCENE: PackedScene = preload("res://Scenes/enemies/splitter.tscn")
const BOMBER_SCENE: PackedScene = preload("res://Scenes/enemies/bomber.tscn")
const SHIELDED_SCENE: PackedScene = preload("res://Scenes/enemies/shielded.tscn")
const TURRET_SCENE: PackedScene = preload("res://Scenes/enemies/turret.tscn")
const CARRIER_SCENE: PackedScene = preload("res://Scenes/enemies/carrier.tscn")
const STEALTH_SCENE: PackedScene = preload("res://Scenes/enemies/stealth.tscn")
const LANCER_SCENE: PackedScene = preload("res://Scenes/enemies/lancer.tscn")
const HORNET_SCENE: PackedScene = preload("res://Scenes/enemies/bosses/boss_hornet.tscn")
const WARDEN_SCENE: PackedScene = preload("res://Scenes/enemies/bosses/boss_warden.tscn")
const GOLIATH_SCENE: PackedScene = preload("res://Scenes/enemies/bosses/boss_goliath.tscn")
const TEMPEST_SCENE: PackedScene = preload("res://Scenes/enemies/bosses/boss_tempest.tscn")
const TYRANT_SCENE: PackedScene = preload("res://Scenes/enemies/bosses/boss_tyrant.tscn")
const FROST_SCENE: PackedScene = preload("res://Scenes/enemies/bosses/boss_frost.tscn")
const MAGMA_SCENE: PackedScene = preload("res://Scenes/enemies/bosses/boss_magma.tscn")
const LEVIATHAN_SCENE: PackedScene = preload("res://Scenes/enemies/bosses/boss_leviathan.tscn")
const NEON_SCENE: PackedScene = preload("res://Scenes/enemies/bosses/boss_neon.tscn")
const HIVEMIND_SCENE: PackedScene = preload("res://Scenes/enemies/bosses/boss_hivemind.tscn")

const PATHS := {
	"simple": "res://Scenes/enemies/simple_enemy.tscn",
	"weaver": "res://Scenes/enemies/weaver_enemy.tscn",
	"tank": "res://Scenes/enemies/tank_enemy.tscn",
	"diver": "res://Scenes/enemies/diver.tscn",
	"sniper": "res://Scenes/enemies/sniper.tscn",
	"kamikaze": "res://Scenes/enemies/kamikaze.tscn",
	"orbiter": "res://Scenes/enemies/orbiter.tscn",
	"splitter": "res://Scenes/enemies/splitter.tscn",
	"bomber": "res://Scenes/enemies/bomber.tscn",
	"shielded": "res://Scenes/enemies/shielded.tscn",
	"turret": "res://Scenes/enemies/turret.tscn",
	"carrier": "res://Scenes/enemies/carrier.tscn",
	"stealth": "res://Scenes/enemies/stealth.tscn",
	"lancer": "res://Scenes/enemies/lancer.tscn",
	"boss_hornet": "res://Scenes/enemies/bosses/boss_hornet.tscn",
	"boss_warden": "res://Scenes/enemies/bosses/boss_warden.tscn",
	"boss_goliath": "res://Scenes/enemies/bosses/boss_goliath.tscn",
	"boss_tempest": "res://Scenes/enemies/bosses/boss_tempest.tscn",
	"boss_tyrant": "res://Scenes/enemies/bosses/boss_tyrant.tscn",
	"boss_frost": "res://Scenes/enemies/bosses/boss_frost.tscn",
	"boss_magma": "res://Scenes/enemies/bosses/boss_magma.tscn",
	"boss_leviathan": "res://Scenes/enemies/bosses/boss_leviathan.tscn",
	"boss_neon": "res://Scenes/enemies/bosses/boss_neon.tscn",
	"boss_hivemind": "res://Scenes/enemies/bosses/boss_hivemind.tscn",
}

static func scene_for(id: String) -> PackedScene:
	if not PATHS.has(id) or not ResourceLoader.exists(String(PATHS[id])):
		return null
	match id:
		"simple": return SIMPLE_SCENE
		"weaver": return WEAVER_SCENE
		"tank": return TANK_SCENE
		"diver": return DIVER_SCENE
		"sniper": return SNIPER_SCENE
		"kamikaze": return KAMIKAZE_SCENE
		"orbiter": return ORBITER_SCENE
		"splitter": return SPLITTER_SCENE
		"bomber": return BOMBER_SCENE
		"shielded": return SHIELDED_SCENE
		"turret": return TURRET_SCENE
		"carrier": return CARRIER_SCENE
		"stealth": return STEALTH_SCENE
		"lancer": return LANCER_SCENE
		"boss_hornet": return HORNET_SCENE
		"boss_warden": return WARDEN_SCENE
		"boss_goliath": return GOLIATH_SCENE
		"boss_tempest": return TEMPEST_SCENE
		"boss_tyrant": return TYRANT_SCENE
		"boss_frost": return FROST_SCENE
		"boss_magma": return MAGMA_SCENE
		"boss_leviathan": return LEVIATHAN_SCENE
		"boss_neon": return NEON_SCENE
		"boss_hivemind": return HIVEMIND_SCENE
	return null

static func has(id: String) -> bool:
	return PATHS.has(id) and ResourceLoader.exists(String(PATHS[id]))

static func is_boss(id: String) -> bool:
	return id.begins_with("boss_") and PATHS.has(id)

static func id_list() -> Array:
	return PATHS.keys()
