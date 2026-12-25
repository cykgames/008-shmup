extends RefCounted
class_name EnemyCommon
## Shared helpers for the ENM roster: pooled enemy-bullet firing, viewport
## queries and the despawn-radius check every custom _physics_process needs.

const ENEMY_BULLET_SCENE: PackedScene = preload("res://Scenes/enemies/enemy_bullet.tscn")
const DEFAULT_VIEWPORT := Vector2(720.0, 1280.0)

static func viewport_size(node: Node) -> Vector2:
	if node != null and node.is_inside_tree():
		var r: Vector2 = (node as CanvasItem).get_viewport_rect().size
		if r.x > 0.0 and r.y > 0.0:
			return r
	return DEFAULT_VIEWPORT

static func off_screen(pos: Vector2, node: Node, margin: float = 40.0) -> bool:
	var vs := viewport_size(node)
	return pos.x < -margin or pos.y < -margin or pos.x > vs.x + margin or pos.y > vs.y + margin

## True when the node is beyond its despawn radius from the player; despawns
## it and returns true so callers can bail out of their movement code.
static func despawn_if_far(node: Node, player: Node, dist: float) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	if node.position.distance_squared_to(player.position) > dist * dist:
		PoolUtil.despawn(node)
		return true
	return false

static func aim_angle_deg(from_pos: Vector2, to_pos: Vector2) -> float:
	return rad_to_deg((to_pos - from_pos).angle())

## Spawn a pooled enemy bullet. Angle convention: 0 deg = +X, 90 deg = +Y
## (down-screen). Speed is clamped to the 9.0 px/tick boss-bullet cap.
static func fire_bullet(from: Node, pos: Vector2, angle_deg: float, speed: float,
		dmg: int, color: Color) -> Node:
	var bullet := PoolUtil.spawn(from, "enemy_bullet", ENEMY_BULLET_SCENE)
	if bullet == null:
		return null
	bullet.call("setup", pos, angle_deg, minf(speed, 9.0), dmg, color)
	return bullet
