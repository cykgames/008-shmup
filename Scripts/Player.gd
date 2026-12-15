extends RigidBody2D
## Touch-first player (008-shmup port of acfaruk/gd-space-shooter).
## Movement: analog vector fed by the HUD from the left virtual joystick
## (002-obby Joystick.gd). Firing: autofire, always on. Aiming: auto-aim locks
## the nearest hostile (enemy or meteor) inside aim_range; with no target the
## ship keeps its current heading (starts facing up). No mouse-look or
## keyboard movement paths remain -- the only key binding is desktop pause.
##
## W6 polish pass adds: pooled bullets + muzzle flash, pooled damage text,
## budgeted camera shake on impact, and a layered thruster (particle trail plus
## a glow quad whose size/alpha track the analog stick magnitude) so thrust
## reads instead of being an on/off hiss.

#SCRIPTS
const Meteor = preload("res://Scripts/Meteor.gd")
const PickUp = preload("res://Scripts/pickups/PickUp.gd")

#SCENES
@export var bullet_scene: PackedScene
@export var info_text: PackedScene
@export var muzzle_flash: PackedScene

#EXPORTS
@export var speed: float = 5
## Auto-aim acquisition radius in px (0 = never acquire).
@export var aim_range: float = 1600.0
## Seconds between autofire shots.
@export var fire_interval: float = 0.2
## Barrel length in px, used to place the muzzle flash at the nose.
@export var muzzle_offset: float = 22.0

signal health_changed(health)
signal energy_changed(energy)
signal score_changed(score)
signal death(final_score)

## Analog move vector (-1..1 per axis), written by HUD every frame.
var move_input := Vector2.ZERO

var health = 100
var energy = 100
var score = 0

var is_energy_reloading = false
var _fire_cooldown := 0.0
## Autofire overheat: continuous fire drains energy; at 0 the weapon locks
## until the reload cycle refills it to 100 (base timer restarted on every
## shot, which starved autofire down to ~1 shot/s -- redesigned here).
var _overheated := false

func _ready():
	# Meteor/Enemy resolve the player through this group instead of a hardcoded
	# node path (paths break as soon as main is nested under a test driver).
	add_to_group("player")

func _physics_process(delta):
	_auto_aim()
	_fire_cooldown -= delta
	if _fire_cooldown <= 0.0:
		shoot()
		_fire_cooldown = fire_interval

	var dir = move_input
	if dir.length() > 1.0:
		dir = dir.normalized()

	position += dir * speed
	_update_thruster(dir.length())

	if is_energy_reloading:
		add_energy(1)
	# Clear overheat whenever energy is full (reload finished OR pickup).
	if _overheated and energy >= 100:
		is_energy_reloading = false
		_overheated = false

## Rotate toward the nearest aim target. Sprite faces -Y, hence +PI/2.
func _auto_aim():
	var best: Node2D = null
	var best_d := aim_range * aim_range
	for t in get_tree().get_nodes_in_group("aim_targets"):
		if not is_instance_valid(t):
			continue
		var d := position.distance_squared_to(t.position)
		if d > 1.0 and d < best_d:
			best_d = d
			best = t
	if best != null:
		rotation = (best.position - position).angle() + PI / 2.0

func shoot():
	if _overheated:
		return
	if energy >= 5:
		var bullet := PoolUtil.spawn(self, "bullet", bullet_scene)
		if bullet != null:
			bullet.call("setup", position, rotation, 35)
			_spawn_muzzle_flash()
		energy -= 5
		emit_signal("energy_changed", energy)
		if energy <= 0:
			_enter_overheat()
	else:
		_enter_overheat()

func _spawn_muzzle_flash() -> void:
	var flash := PoolUtil.spawn_fx(self, "muzzle_flash", muzzle_flash)
	if flash == null:
		return
	var tip: Vector2 = position + Vector2(0, -muzzle_offset).rotated(rotation)
	flash.call("setup", tip, rotation)

## Layered thruster: the GPU trail stays on/off (changing `amount` would
## reallocate the particle buffer), the glow quad carries the analog strength.
func _update_thruster(magnitude: float) -> void:
	if magnitude > 0.01:
		start_turbine()
		$thruster_glow.visible = true
		var k := clampf(magnitude, 0.0, 1.0)
		$thruster_glow.scale = Vector2(0.16 + 0.08 * k, 0.24 + 0.26 * k)
		$thruster_glow.modulate.a = 0.25 + 0.45 * k
	else:
		stop_turbine()
		$thruster_glow.visible = false

func _enter_overheat():
	_overheated = true
	is_energy_reloading = false
	$energy_timer.start()
	if !$no_energy_sound.playing:
		$no_energy_sound.play()

func start_turbine():
	if ! $turbine_sound.playing:
		$turbine_sound.play()
		$turbine_particles.emitting = true
		$thruster_core.emitting = true

func stop_turbine():
	if $turbine_sound.playing:
		$turbine_sound.stop()
		$turbine_particles.emitting = false
		$thruster_core.emitting = false

func add_health(amount):
	health = clamp(health + amount, 0, 100)
	_create_info(str(amount) + "HP", Color(1, 0, 0) if amount < 0 else Color(0, 1, 0))
	emit_signal("health_changed", health)
	if health == 0:
		emit_signal("death", score)

func add_energy(amount):
	energy = clamp(energy + amount, 0, 100)
	$energy_timer.start()
	emit_signal("energy_changed", energy)

func add_score(amount):
	score = max(0, score + amount)
	emit_signal("score_changed", score)

func _on_player_body_entered(body):
	if body is Meteor && ! $crash_sound.playing:
		$crash_sound.play()
		var crash_velocity = clamp((body.linear_velocity - linear_velocity).length(), 0, 800) / 800
		var health_penalty = floor(lerp(0, 30, crash_velocity * body.mass))
		if health_penalty > 0:
			PoolUtil.shake(self, 4.0 + 14.0 * crash_velocity)
		add_health(-health_penalty)
	elif body is PickUp:
		body.pickup(self)

func _on_energy_timer_timeout():
	is_energy_reloading = true

func _create_info(info, color):
	var new_info_text := PoolUtil.spawn_fx(self, "info_text", info_text)
	if new_info_text != null:
		new_info_text.call("setup", info, position, color)

#GROUP restartable
func restart():
	position = Vector2(0, 0)
	rotation = 0.0
	move_input = Vector2.ZERO
	_fire_cooldown = 0.0
	_overheated = false
	is_energy_reloading = false
	add_health(100)
	add_energy(100)
	add_score(-score)
