extends Node2D
class_name BossDefeatFx
## Boss defeat chain (008-shmup VFX uplift, weapons_pickups.md 4.2).
##
## 6 staggered explosions around a centre over ~1.2 s (existing explosion
## scene via PoolUtil.spawn_fx), then a final flash + shake. Self-despawns
## after ~1.6 s. Pooled via PoolUtil.spawn_fx key "boss_defeat_fx".
## Headless-safe: autoload access is guarded, no texture work in _init.

const EXPLOSION_SCENE := preload("res://Scenes/effects/explosion.tscn")
const COUNT := 6
const STAGGER := 0.2
const LIFETIME := 1.6

var _t := 0.0
var _next := 0
var _center := Vector2.ZERO
var _radius := 60.0
var _boss_color := Color(1, 0.6, 0.3)
var _final_done := false
var _done := false

func setup(center: Vector2, radius: float, boss_color: Color) -> void:
	_center = center
	position = center
	_radius = maxf(radius, 1.0)
	_boss_color = boss_color
	_t = 0.0
	_next = 0
	_final_done = false
	_done = false
	visible = true
	var vfx := get_node_or_null("/root/VisualFx")
	if vfx != null and vfx.has_method("flash"):
		vfx.flash(_boss_color, 0.35, 4.0)

func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	while _next < COUNT and _t >= float(_next) * STAGGER:
		_spawn_explosion()
		_next += 1
	if not _final_done and _t >= float(COUNT) * STAGGER:
		_final_done = true
		var vfx := get_node_or_null("/root/VisualFx")
		if vfx != null and vfx.has_method("flash"):
			vfx.flash(Color(1, 1, 1), 0.9, 2.5)
		PoolUtil.shake(self, 26.0)
	if _t >= LIFETIME:
		_done = true
		visible = false
		PoolUtil.despawn(self)

func _spawn_explosion() -> void:
	var ang := randf() * TAU
	var dist := randf() * _radius
	var pos := _center + Vector2(cos(ang), sin(ang)) * dist
	var fx := PoolUtil.spawn_fx(self, "explosion", EXPLOSION_SCENE)
	if fx != null and fx.has_method("setup"):
		fx.call("setup", pos)
