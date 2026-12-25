extends RigidBody2D
## Enemy body (008-shmup). W6 added three things on top of the base chaser:
##  * movement *families* (straight / weave / hold) selected per enemy scene,
##    so a wave's enemy mix is a structural difference, not a hue swap;
##  * hit points, with a pooled spark burst for hits that do not kill;
##  * off-screen recycling through PoolManager instead of queue_free(), plus a
##    despawn radius -- the base version flew forever once it missed the
##    player, which is what made the enemy count grow without bound.

const Bullet = preload("res://Scripts/Bullet.gd")
const Player = preload("res://Scripts/Player.gd")

@export var explosion: PackedScene
@export var info_text: PackedScene
@export var spark: PackedScene

## Raiden rebuild: base grunts also roll for power-up drops on death (the
## new enemy types emit their own drop_roll with tuned odds; this is the
## fallback path for simple/weaver/tank). Listened to by LevelRunner.
signal drop_roll(pos: Vector2, elite: bool)
## Base drop chance per kill (weapons_pickups.md: ~8% grunt kill).
@export var drop_chance: float = 0.08
## Per-death guard so a subclass that emits its own drop_roll (always, with
## its own odds) does not get a second base roll on top via destroy().
var _drop_emitted := false

## Idempotent drop emit: subclasses call this from their destroy() overrides;
## the base destroy() calls it for the random base-grunt roll.
func emit_drop(pos: Vector2, elite: bool) -> void:
	if _drop_emitted:
		return
	_drop_emitted = true
	emit_signal("drop_roll", pos, elite)

@export var speed: float
## straight = base homing chase, weave = lateral oscillation, hold = slow drift.
@export var move_pattern: StringName = &"straight"
@export var hp: int = 1
@export var points: int = 10
@export var weave_amplitude: float = 110.0
@export var weave_period: float = 2.4
## Recycle once this far from the player (base version never despawned).
@export var despawn_distance: float = 1700.0

var player: Node = null

var _hp_left := 1
var _age := 0.0

func _ready():
	# contact_monitor / max_contacts_reported live in enemy.tscn: setting them
	# here would touch the physics server on every pool re-acquire, which can
	# happen inside a body_entered callback (flush) and gets rejected.
	player = get_tree().get_first_node_in_group("player")
	add_to_group("aim_targets")
	add_to_group("enemies")

## Group membership must not survive a pool detach (groups persist across
## remove_child, and WaveDirector/Player iterate these groups every frame).
func _exit_tree():
	remove_from_group("aim_targets")
	remove_from_group("enemies")

func setup(pos, dist = 1000):
	position = pos
	rotation_degrees = randi() % 360
	move_local_y(-dist)
	_hp_left = maxi(1, hp)
	_age = 0.0
	_drop_emitted = false

func _physics_process(delta):
	_age += delta
	if player != null and is_instance_valid(player):
		var d: Vector2 = player.position - position
		if d.length_squared() > despawn_distance * despawn_distance:
			PoolUtil.despawn(self)
			return
		# Face the player (sprite faces -Y). Computed instead of look_at():
		# look_at() errors when the target coincides with our position.
		if d.length_squared() > 1.0:
			rotation = d.angle() + PI / 2.0
	match move_pattern:
		&"weave":
			position.x += cos(_age * TAU / weave_period) * weave_amplitude * delta
			move_local_y(-speed * 0.6)
		&"hold":
			move_local_y(-speed * 0.5)
		_:
			move_local_y(-speed)

func _on_enemy_body_entered(body):
	if not PoolUtil.is_live(self):
		return
	var live_player := player if (player != null and is_instance_valid(player)) else null
	if body is Bullet:
		_hp_left -= 1
		if _hp_left > 0:
			_spawn_spark()
			return
		if live_player != null:
			live_player.add_score(points)
		_create_info("+ " + str(points) + "P", Color(0, 1, 0))
		PoolUtil.shake(self, 5.0)
		destroy()
	elif body is Player:
		if live_player != null:
			live_player.add_health(-10)
		destroy()

func _create_info(info, color):
	var new_info_text := PoolUtil.spawn_fx(self, "info_text", info_text)
	if new_info_text != null:
		new_info_text.call("setup", info, position, color)

func _spawn_spark() -> void:
	var fx := PoolUtil.spawn_fx(self, "spark", spark)
	if fx != null:
		fx.call("setup", position)

func destroy():
	var new_explosion := PoolUtil.spawn_fx(self, "explosion", explosion)
	if new_explosion != null:
		new_explosion.call("setup", position)
	if not _drop_emitted and drop_chance > 0.0 and randf() < drop_chance:
		emit_drop(position, false)
	PoolUtil.despawn(self)
