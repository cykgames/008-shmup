extends Node2D
class_name BombBlast
## Bomb screen-clear blast (008-shmup VFX uplift, weapons_pickups.md 4.1).
##
## Expanding ring drawn with _draw() plus a scaled additive glow sprite,
## a white VisualFx flash and a spark-burst reuse. Slow-mo is the caller's
## job (Engine.time_scale); this node only owns the visual and self-despawns
## after ~0.6 s. Pooled via PoolUtil.spawn_fx key "bomb_blast".
## Headless-safe: autoload access is guarded, no texture work in _init.

const LIFETIME := 0.6
const SPARK_SCENE := preload("res://Scenes/effects/spark_burst.tscn")

var _t := 0.0
var _radius := 300.0
var _done := false

func setup(pos: Vector2, radius: float) -> void:
	position = pos
	_radius = maxf(radius, 1.0)
	_t = 0.0
	_done = false
	visible = true
	var vfx := get_node_or_null("/root/VisualFx")
	if vfx != null and vfx.has_method("flash"):
		vfx.flash(Color(1, 1, 1), 0.8, 3.0)
	PoolUtil.shake(self, 26.0)
	var spark := PoolUtil.spawn_fx(self, "spark", SPARK_SCENE)
	if spark != null and spark.has_method("setup"):
		spark.call("setup", pos)
	_update_visual(0.0)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	var k := clampf(_t / LIFETIME, 0.0, 1.0)
	_update_visual(k)
	queue_redraw()
	if _t >= LIFETIME:
		_done = true
		visible = false
		PoolUtil.despawn(self)

func _update_visual(k: float) -> void:
	var glow := get_node_or_null("glow") as Sprite2D
	if glow != null:
		var s := lerpf(0.2, _radius * 2.2 / 128.0, 1.0 - pow(1.0 - k, 2.0))
		glow.scale = Vector2(s, s)
		var m := glow.modulate
		m.a = 0.9 * (1.0 - k)
		glow.modulate = m

func _draw() -> void:
	if _done:
		return
	var k := clampf(_t / LIFETIME, 0.0, 1.0)
	var ease := 1.0 - pow(1.0 - k, 2.0)
	var r := _radius * ease
	var alpha := 0.95 * (1.0 - k)
	if r > 1.0 and alpha > 0.01:
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 64,
			Color(1, 1, 1, alpha), 6.0 * (1.0 - k) + 2.0, true)
		draw_arc(Vector2.ZERO, r * 0.7, 0.0, TAU, 48,
			Color(1.0, 0.75, 0.35, alpha * 0.8), 4.0 * (1.0 - k) + 1.5, true)
