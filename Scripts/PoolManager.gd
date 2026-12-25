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
	#
	# prewarm == max_live for every pool whose working set the game actually
	# reaches. That is deliberate: the W6 gate asserts *zero* fresh
	# instantiations in a steady-state window, and any pool prewarmed below its
	# real working set legitimately grows inside that window (W6 review
	# CODE HIGH-1: explosion prewarm 4 vs a working set of 5-6 made the release
	# gate RED). Prewarm is progressive (PREWARM_BATCH per frame), so the whole
	# table is built inside ~0.7 s of the first gameplay frame and scene load
	# time is unaffected.
	#
	# meteor_big must cover the largest authored wave cap (WaveDirector
	# "Stone Rain" = 34) -- at the previous cap of 12 every denial fell through
	# PoolUtil's fallback to instantiate()+queue_free(), which is the churn this
	# pass exists to remove (W6 review PERF F1 / CODE MEDIUM-1).
	_add("bullet", bullet_scene, 72, 64, 0)
	_add("enemy_simple", enemy_simple_scene, 12, 12, 0)
	_add("enemy_weaver", enemy_weaver_scene, 10, 10, 0)
	_add("enemy_tank", enemy_tank_scene, 6, 6, 0)
	_add("meteor_big", meteor_big_scene, 40, 40, 0)
	_add("meteor_medium", meteor_medium_scene, 20, 20, 0)
	_add("meteor_small", meteor_small_scene, 24, 24, 0)
	_add("pickup_health", pickup_health_scene, 6, 6, 0)
	_add("pickup_energy", pickup_energy_scene, 6, 6, 0)
	# FX: 6*96 + 8*24 + 10*16 = 928 charge at full occupancy vs a 900 budget,
	# so the budget branch in acquire() is the binding limit (it used to be
	# unreachable because the per-pool caps bound first -- W6 review PERF F6).
	_add("explosion", explosion_scene, 6, 6, 96)
	_add("spark", spark_scene, 8, 8, 24)
	_add("muzzle_flash", muzzle_flash_scene, 10, 10, 16)
	_add("info_text", info_text_scene, 24, 24, 0)
	# --- raiden rebuild pools (integration 2026-12-25) -----------------------
	# Enemy bullets, bomb/defeat FX, power pickups and the full enemy registry
	# (14 grunts + 10 bosses). All guarded: scenes that do not exist yet are
	# skipped so the menu/headless paths keep working.
	_add_if_missing("enemy_bullet", "res://Scenes/enemies/enemy_bullet.tscn", 64, 32, 0)
	_add_if_missing("bomb_blast", "res://Scenes/effects/bomb_blast.tscn", 4, 2, 0)
	_add_if_missing("boss_defeat_fx", "res://Scenes/effects/boss_defeat_fx.tscn", 2, 1, 0)
	_add_if_missing("pickup_power", "res://Scenes/pickups/power_pickup.tscn", 8, 4, 0)
	_add_if_missing("enemy_mine", "res://Scenes/enemies/mine.tscn", 16, 8, 0)
	if ResourceLoader.exists("res://Scripts/enemies/EnemyRegistry.gd"):
		var registry = load("res://Scripts/enemies/EnemyRegistry.gd")
		if registry != null and registry.has_method("id_list"):
			for id in registry.call("id_list"):
				var scene: PackedScene = registry.call("scene_for", String(id))
				if scene == null:
					continue
				var is_boss: bool = bool(registry.call("is_boss", String(id)))
				_add_if_missing("enemy_" + String(id), "", 0, 0, 0, scene,
					2 if is_boss else 12, 2 if is_boss else 6)

func _add_if_missing(key: String, path: String, max_live: int, prewarm: int, cost: int,
		scene: PackedScene = null, max_live_b: int = -1, prewarm_b: int = -1) -> void:
	if _pools.has(key):
		return
	if scene == null:
		if path == "" or not ResourceLoader.exists(path):
			return
		scene = load(path)
	_add(key, scene, max_live if max_live_b < 0 else max_live_b,
		prewarm if prewarm_b < 0 else prewarm_b, cost)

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

func has_pool(key: String) -> bool:
	return _pools.has(key)

## Particle charge currently held by live FX instances, and the budget it is
## charged against. Exposed as methods so the W6 gate reads exactly the values
## acquire() enforces instead of re-deriving them from the exports.
func live_particles() -> int:
	return fx_live

func fx_budget() -> int:
	return fx_particle_budget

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
		node.set_meta("pool_fx", false)
		# Only refund while the node is still counted live: release_all() has
		# already refunded the whole budget, and a late release_node() on a
		# parked node must not subtract a second time.
		if bool(node.get_meta(ObjectPool.META_LIVE, false)):
			fx_live = maxi(0, fx_live - pool.particle_cost)
	pool.release(node)

func release_all() -> void:
	for pool in _order:
		pool.release_all()
	# Every live FX instance just went back to its pool, so no particle charge
	# is outstanding any more. ObjectPool.release() cannot refund per node from
	# here (the pool does not own the budget), so without this the budget leaked
	# upward across restarts and the W6 gate's tightened-budget probe started
	# from a non-zero baseline and was denied on its very first acquire
	# (W6 review PERF F6).
	fx_live = 0

## Largest number of instances any single pool may ever hold. The W6 gate uses
## this to prove the meteor pool can cover the biggest authored wave demand
## (W6 review PERF F1: waves asked for up to 34 rocks while the pool was capped
## at 12, so every denial churned a fresh instantiate + queue_free).
func pool_max_live(key: String) -> int:
	var pool = _pools.get(key, null)
	return 0 if pool == null else int(pool.get("max_live"))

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
		pool.reset_window()

## Total fresh instantiations that bypassed the pools entirely (PoolUtil's
## no-pool fallback path). Reported next to alloc_peak() so the W6 gate cannot
## be green while the game churns un-pooled nodes -- the meteor pool
## saturation bug (W6 review PERF F1) was invisible precisely because this
## path never touched ObjectPool counters.
func total_fallback_instantiates() -> int:
	return PoolUtil.fallback_instantiates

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
