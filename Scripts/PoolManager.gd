extends Node
## Central object-pool registry (008-shmup W6 perf pass).
##
## Every gameplay entity (bullets, enemies, meteors, pickups) and every FX
## (explosions, sparks, muzzle flashes, score popups) is created at most
## max_live times per key and then recycled through ObjectPool, so a normal
## play session performs zero PackedScene.instantiate() calls after the pools
## saturate. Prewarm is progressive (a few instances per frame) so scene load
## time is unchanged -- the instances are built while the first second of
## gameplay is already running.
##
## FX pools additionally charge a particle budget (particle_cost per live
## instance). When the budget is exhausted acquire() returns null instead of
## spawning more particles: the visual degrades, the frame time does not.
##
## Lookup contract for callers: get_tree().get_first_node_in_group("pool_manager")
## -- managers must tolerate a missing manager (main_menu has no pools node).

class_name PoolManager

const PREWARM_BATCH := 6

@export_group("Entity scenes")
@export var bullet_scene: PackedScene
@export var enemy_simple_scene: PackedScene
@export var enemy_weaver_scene: PackedScene
@export var enemy_tank_scene: PackedScene
@export var meteor_big_scene: PackedScene
@export var meteor_medium_scene: PackedScene
@export var meteor_small_scene: PackedScene
@export var pickup_health_scene: PackedScene
@export var pickup_energy_scene: PackedScene

@export_group("FX scenes")
@export var explosion_scene: PackedScene
@export var info_text_scene: PackedScene
@export var muzzle_flash_scene: PackedScene
@export var spark_scene: PackedScene

## Hard cap on particle instances held by the FX pools at once.
@export var fx_particle_budget: int = 900

var fx_live := 0
var fx_denials := 0
var fx_claims := 0

var _pools: Dictionary = {}
var _order: Array[ObjectPool] = []
var _fx_keys: Dictionary = {}
var _alloc_peak := 0
var _root: Node = null

func _ready() -> void:
	add_to_group("pool_manager")
	_root = get_parent()
	# key, scene, max_live, prewarm, particle_cost
	_add("bullet", bullet_scene, 72, 48, 0)
	_add("enemy_simple", enemy_simple_scene, 12, 8, 0)
	_add("enemy_weaver", enemy_weaver_scene, 10, 6, 0)
	_add("enemy_tank", enemy_tank_scene, 6, 4, 0)
	_add("meteor_big", meteor_big_scene, 12, 10, 0)
	_add("meteor_medium", meteor_medium_scene, 20, 16, 0)
	_add("meteor_small", meteor_small_scene, 24, 20, 0)
	_add("pickup_health", pickup_health_scene, 6, 4, 0)
	_add("pickup_energy", pickup_energy_scene, 6, 4, 0)
	_add("explosion", explosion_scene, 6, 4, 96)
	_add("spark", spark_scene, 10, 6, 24)
	_add("muzzle_flash", muzzle_flash_scene, 12, 8, 16)
	_add("info_text", info_text_scene, 24, 16, 0)

func _add(key: String, scene: PackedScene, max_live: int, prewarm: int, cost: int) -> void:
	var pool := ObjectPool.new()
	pool.configure(key, scene, _root, max_live, prewarm, cost)
	_pools[key] = pool
	_order.append(pool)
	if cost > 0:
		_fx_keys[key] = true

# ------------------------------------------------------------------ public API

func pool_for(key: String) -> ObjectPool:
	return _pools.get(key)

func pool_keys() -> Array[String]:
	var keys: Array[String] = []
	for pool in _order:
		keys.append(pool.key)
	return keys

func acquire(key: String) -> Node:
	var pool: ObjectPool = _pools.get(key)
	if pool == null:
		return null
	var is_fx: bool = _fx_keys.has(key)
	if is_fx and fx_live + pool.particle_cost > fx_particle_budget:
		pool.denials += 1
		fx_denials += 1
		return null
	var node := pool.acquire()
	if node == null:
		return null
	if is_fx:
		fx_live += pool.particle_cost
		fx_claims += 1
		node.set_meta("pool_fx", true)
	return node

## Release any gameplay entity: pooled nodes go back to their pool, anything
## else falls back to queue_free() so the old call sites stay safe.
func release_node(node: Node) -> void:
	if not is_instance_valid(node):
		return
	var key := String(node.get_meta("pool_key", ""))
	var pool: ObjectPool = _pools.get(key)
	if pool == null:
		node.queue_free()
		return
	if bool(node.get_meta("pool_fx", false)):
		fx_live = maxi(0, fx_live - pool.particle_cost)
		node.set_meta("pool_fx", false)
	pool.release(node)

func release_all() -> void:
	for pool in _order:
		pool.release_all()

func total_created() -> int:
	var n := 0
	for pool in _order:
		n += pool.created
	return n

func total_reused() -> int:
	var n := 0
	for pool in _order:
		n += pool.reused
	return n

func total_denials() -> int:
	var n := 0
	for pool in _order:
		n += pool.denials
	return n

## Highest number of fresh instantiations performed in a single frame since
## the last reset -- the W6 test drives this to prove steady-state allocation
## is zero (not merely "low").
func alloc_peak() -> int:
	return _alloc_peak

func reset_alloc_peak() -> void:
	_alloc_peak = 0
	for pool in _order:
		pool.end_frame()

# ------------------------------------------------------------------ frame tick

func _process(_delta: float) -> void:
	var fresh := 0
	for pool in _order:
		fresh += pool.alloc_this_frame
		pool.end_frame()
	_alloc_peak = maxi(_alloc_peak, fresh)
	_prewarm_step()

## Progressive prewarm: spread prewarm instances over frames so main.tscn
## load time stays at baseline while the pools still saturate within ~1 s.
func _prewarm_step() -> void:
	var budget := PREWARM_BATCH
	for pool in _order:
		if budget <= 0:
			return
		while pool.created < pool.prewarm and budget > 0:
			pool.prewarm_one()
			budget -= 1

# --------------------------------------------------------------- group restart

#GROUP restartable
func restart() -> void:
	release_all()
	fx_live = 0
	fx_denials = 0
	fx_claims = 0

## Prewarmed instances are parentless, so this node is their only owner: free
## them when the scene goes away instead of leaking ~150 instances.
## NOTE: a bare get_tree().quit() does not run the tree teardown, so a headless
## harness that quits without freeing main still reports these as leaked
## instances at exit (bounded by the pool caps, never per-frame growth).
func _exit_tree() -> void:
	_free_parked()

## quit() never frees the scene tree, so _exit_tree alone would not run on a
## plain headless exit -- Node.predelete does fire there.
func _free_parked() -> void:
	for pool in _order:
		pool.clear()
