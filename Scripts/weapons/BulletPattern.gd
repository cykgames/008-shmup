class_name BulletPattern
extends RefCounted
## Pure, headless-testable helpers for bullet volley geometry and steering.
## No scene access, no state: every function is deterministic.

## Symmetric fan of `count` shot angles (degrees) spanning `spread_deg`
## total, centred on 0. count <= 1 returns [0.0].
static func fan_offsets(count: int, spread_deg: float) -> Array:
	if count <= 1:
		return [0.0]
	var step := spread_deg / float(count - 1)
	var out: Array = []
	for i in range(count):
		out.append(-spread_deg * 0.5 + step * float(i))
	return out

## Rotate `current_dir` toward `target_dir` (a desired heading vector) by at
## most `turn_rate` degrees per second * `delta`. Returns a unit vector.
## Never rotates more than the turn-rate budget, even for a 180-degree turn.
static func homing_step(current_dir: Vector2, target_dir: Vector2, turn_rate: float, delta: float) -> Vector2:
	var cur := current_dir.normalized()
	var tgt := target_dir.normalized()
	if cur == Vector2.ZERO or tgt == Vector2.ZERO:
		return cur
	var max_turn := deg_to_rad(maxf(turn_rate, 0.0) * maxf(delta, 0.0))
	var signed := signed_angle_between(cur, tgt)
	if absf(signed) <= max_turn:
		return tgt
	return cur.rotated(max_turn if signed > 0.0 else -max_turn)

## Signed smallest angle from `from` to `to` (radians, CCW positive).
static func signed_angle_between(from: Vector2, to: Vector2) -> float:
	var a := from.normalized()
	var b := to.normalized()
	return atan2(a.x * b.y - a.y * b.x, a.dot(b))
