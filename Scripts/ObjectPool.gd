extends RefCounted
class_name ObjectPool
## Generic scene pool used by PoolManager (008-shmup W6 perf pass).
##
## Why: the base game instantiates a bullet per shot, a meteor per physics
## frame until the cap is hit, and an explosion/info-text per kill, then
## queue_free()s them. That is steady per-frame allocation + physics-body
## churn. Here a node is instantiated at most max_live times per key; after
## that the pool only moves nodes in and out of the scene tree.
##
## Lifecycle: acquire() -> node is added to spawn_root (node._ready() runs, so
## entity scripts re-resolve their references on every reuse); release(node) ->
## node is deactivated immediately and detached on the next deferred tick
## (never detach a body from inside its own physics callback).
##
## Counters (created / reused / denials / alloc_this_frame) are what the W6
## structural test asserts on -- created must stop growing in steady state.

var key: String = ""
var scene: PackedScene = null
var max_live: int = 32
var prewarm: int = 0
## Particle budget this pool charges PoolManager per live instance.
var particle_cost: int = 0

var created: int = 0
var reused: int = 0
var acquired: int = 0
var released: int = 0
var denials: int = 0
## Instances that died while parked (defensive; must stay 0).
var dropped: int = 0
var live: int = 0
var alloc_this_frame: int = 0
var max_alloc_per_frame: int = 0

var _free: Array[Node] = []
var _spawn_root: Node = null
var _closed := false

const META_MANAGED := "pool_managed"
const META_LIVE := "pool_live"
const META_DEFAULTS := "pool_defaults"


func configure(p_key: String, p_scene: PackedScene, p_root: Node,
		p_max: int, p_prewarm: int, p_cost: int) -> void:
	key = p_key
	scene = p_scene
	_spawn_root = p_root
	max_live = p_max
	prewarm = mini(p_prewarm, p_max)
	particle_cost = p_cost


## Instantiate one idle instance without touching the tree (progressive
## prewarm: PoolManager spreads these across frames so load time is flat).
func prewarm_one() -> void:
	if created >= max_live:
		return
	var node := _make()
	if node != null:
		_free.append(node)


func acquire() -> Node:
	var node: Node = null
	while not _free.is_empty() and node == null:
		# Pop through a Variant: reading a dangling instance straight into a
		# typed `Node` variable raises "previously freed instance" before any
		# validity check can run.
		var raw: Variant = _free.pop_back()
		if is_instance_valid(raw):
			node = raw
		else:
			dropped += 1
			created = maxi(0, created - 1)
	if node == null:
		if scene == null or created >= max_live:
			denials += 1
			return null
		node = _make()
		if node == null:
			denials += 1
			return null
	else:
		reused += 1
	_activate(node)
	_spawn_root.add_child(node)
	node.set_meta(META_LIVE, true)
	node.set_meta("pool_key", key)
	acquired += 1
	live += 1
	return node


func release(node: Node) -> void:
	if not is_instance_valid(node) or not bool(node.get_meta(META_LIVE, false)):
		return
	node.set_meta(META_LIVE, false)
	live = maxi(0, live - 1)
	released += 1
	_deactivate(node)
	_finish_release.call_deferred(node)


func release_all() -> void:
	for child in _spawn_root.get_children():
		# pool_key must match: PoolManager.release_all() calls this on every
		# pool, and without the key check each pool would swallow every managed
		# node in the scene -- a restart would then hand explosions to code
		# that asks for bullets.
		if bool(child.get_meta(META_MANAGED, false)) \
				and bool(child.get_meta(META_LIVE, false)) \
				and String(child.get_meta("pool_key", "")) == key:
			release(child)


## Free every parked instance. Prewarmed instances have no parent, so nothing
## else owns them once the pool's owner leaves the tree -- without this they
## show up as leaked ObjectDB instances at exit.
func clear() -> void:
	_closed = true
	for node in _free:
		if is_instance_valid(node):
			node.free()
	_free.clear()


func end_frame() -> void:
	alloc_this_frame = 0


func _make() -> Node:
	if scene == null:
		return null
	var node: Node = scene.instantiate()
	if node == null:
		return null
	created += 1
	alloc_this_frame += 1
	max_alloc_per_frame = maxi(max_alloc_per_frame, alloc_this_frame)
	node.set_meta(META_MANAGED, true)
	node.set_meta(META_LIVE, false)
	node.set_meta(META_DEFAULTS, _capture(node))
	_deactivate(node)
	return node


func _finish_release(node: Node) -> void:
	if not is_instance_valid(node):
		return
	var parent := node.get_parent()
	if parent != null:
		parent.remove_child(node)
	if _closed:
		node.free()
		return
	_free.append(node)


func _capture(node: Node) -> Dictionary:
	var d := {"visible": true, "layer": 0, "mask": 0, "freeze": false, "freeze_mode": 0}
	if node is CanvasItem:
		d["visible"] = (node as CanvasItem).visible
	if node is PhysicsBody2D:
		var body := node as PhysicsBody2D
		d["layer"] = body.collision_layer
		d["mask"] = body.collision_mask
	if node is RigidBody2D:
		var rb := node as RigidBody2D
		d["freeze"] = rb.freeze
		d["freeze_mode"] = rb.freeze_mode
	return d


## Physics-body state changes (collision layer/mask, freeze mode) are rejected
## by the physics server while it is flushing queries -- and acquire/release
## legitimately happen inside body_entered callbacks (a bullet killing an enemy
## spawns the explosion in the same callback). Everything the server owns is
## therefore applied with set_deferred(); plain property writes (velocity,
## visible, process flags) are safe immediately and stay immediate.
func _activate(node: Node) -> void:
	var d: Dictionary = node.get_meta(META_DEFAULTS, {})
	if node is CanvasItem:
		(node as CanvasItem).visible = bool(d.get("visible", true))
	if node is PhysicsBody2D:
		node.set_deferred("collision_layer", int(d.get("layer", 1)))
		node.set_deferred("collision_mask", int(d.get("mask", 1)))
	if node is RigidBody2D:
		node.set_deferred("freeze", bool(d.get("freeze", false)))
		node.set_deferred("freeze_mode", int(d.get("freeze_mode", 0)))
		(node as RigidBody2D).linear_velocity = Vector2.ZERO
		(node as RigidBody2D).angular_velocity = 0.0
	node.set_process(true)
	node.set_physics_process(true)


func _deactivate(node: Node) -> void:
	if node is CanvasItem:
		(node as CanvasItem).visible = false
	if node is PhysicsBody2D:
		node.set_deferred("collision_layer", 0)
		node.set_deferred("collision_mask", 0)
	if node is RigidBody2D:
		node.set_deferred("freeze", true)
		node.set_deferred("freeze_mode", RigidBody2D.FREEZE_MODE_KINEMATIC)
		(node as RigidBody2D).linear_velocity = Vector2.ZERO
		(node as RigidBody2D).angular_velocity = 0.0
	node.set_process(false)
	node.set_physics_process(false)
