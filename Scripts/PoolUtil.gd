extends RefCounted
class_name PoolUtil
## Thin static facade over PoolManager so entity scripts stay readable and
## every spawn/despawn site keeps working when no pool manager exists (the
## main_menu scene runs MeteorManager without pools).

static func manager(node: Node) -> Node:
	if node == null or not node.is_inside_tree():
		return null
	return node.get_tree().get_first_node_in_group("pool_manager")

## Spawn by pool key; falls back to instantiating `fallback` when the pool is
## missing or exhausted. The returned node is already in the tree.
static func spawn(node: Node, key: String, fallback: PackedScene, parent: Node = null) -> Node:
	var mgr := manager(node)
	if mgr != null:
		var pooled: Node = mgr.call("acquire", key)
		if pooled != null:
			return pooled
	if fallback == null:
		return null
	var host: Node = parent if parent != null else node.get_parent()
	if host == null:
		return null
	var fresh: Node = fallback.instantiate()
	host.add_child(fresh)
	return fresh

## Spawn a purely cosmetic FX: returns null when the particle budget denied it
## (no fallback instantiate -- that is the whole point of the budget).
static func spawn_fx(node: Node, key: String, fallback: PackedScene, parent: Node = null) -> Node:
	var mgr := manager(node)
	if mgr == null:
		return spawn(node, key, fallback, parent)
	return mgr.call("acquire", key)

static func despawn(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if bool(node.get_meta("pool_managed", false)):
		var mgr := manager(node)
		if mgr != null:
			mgr.call("release_node", node)
		else:
			node.queue_free()
		return
	if bool(node.get_meta("pool_live", false)):
		return
	node.queue_free()

## True while `node` is a live, in-tree instance. A released pooled body stays
## in the physics server until the deferred detach runs, so it can still be
## handed a body_entered signal after it died -- every contact handler must
## check this before touching the world.
static func is_live(node: Node) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() \
		and bool(node.get_meta("pool_live", true))

static func shake(node: Node, amount: float) -> void:
	if node == null or not node.is_inside_tree():
		return
	var target := node.get_tree().get_first_node_in_group("screen_shake")
	if target != null:
		target.call("request", amount)
