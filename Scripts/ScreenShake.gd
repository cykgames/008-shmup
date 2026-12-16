extends Node
## Camera trauma shake with a hard request budget (008-shmup W6).
##
## Budget rule: requests draw from a pool refilled at budget_per_second, and a
## single request is clamped to max_single_request. A meteor field chain-
## exploding therefore cannot stack into a strobe -- the shake simply stops
## responding once the budget is empty. Trauma decays quadratically so small
## hits fade out fast and big ones still read.
##
## Lives as a child of player/cam and only writes Camera2D.offset, so it never
## fights the player's rotation or the camera's drag margins.
##
## W6 review VISUAL F-08 (feel fixes, budget unchanged):
##  * decay 5.5 -> 1.4. At 5.5 a full-trauma shake drained in 0.18 s = 11
##    frames, which reads as a pop, not a shake.
##  * max_single_request 18 -> 26. A single clamped request used to set trauma
##    to exactly 1.0, so the top third of the impact range (Player requests
##    4.0 + 14.0 * crash_velocity) was visually identical to a mid crash.
##  * the per-frame randf() offset was white noise at the render rate -- a
##    strobe. The offset is now a low-passed jitter retargeted at jitter_hz,
##    so the camera travels instead of teleporting.

class_name ScreenShake

@export var max_offset := 26.0
@export var decay := 1.4
## Shake "pixels" available per second of real time.
## W6 review N-03: 26.0 equalled max_single_request, so five kills inside one
## second drained the whole pool and a player crash in the same second got
## take = 0 -- no shake at all. 45.0 keeps the hard cap the previous round
## asked for while leaving crash headroom after a kill chain.
@export var budget_per_second := 45.0
## Largest single request that is honoured.
@export var max_single_request := 26.0
## How often the shake retargets, in Hz. Below the render rate on purpose: the
## camera should sweep between targets, not resample every frame.
@export var jitter_hz := 24.0
## How fast the offset chases the current target (1/s).
@export var jitter_follow := 22.0

var _trauma := 0.0
var _fill := 0.0
var _cam: Camera2D = null
var _jitter_t := 0.0
var _jitter_target := Vector2.ZERO
var _jitter := Vector2.ZERO

func _ready() -> void:
	add_to_group("screen_shake")
	_cam = get_parent() as Camera2D
	_fill = budget_per_second

func request(amount: float) -> void:
	var want := clampf(amount, 0.0, max_single_request)
	if want <= 0.0:
		return
	var take := minf(want, _fill)
	if take <= 0.0:
		return
	_fill -= take
	_trauma = clampf(_trauma + take / max_single_request, 0.0, 1.0)

## Current shake magnitude in scene pixels (0 at rest). Used by the W6 test to
## prove a chain of requests cannot exceed the max_offset budget.
func magnitude() -> float:
	return _trauma * _trauma * max_offset

func _process(delta: float) -> void:
	_fill = minf(_fill + budget_per_second * delta, budget_per_second)
	if _trauma <= 0.001:
		_trauma = 0.0
		_jitter = Vector2.ZERO
		_jitter_target = Vector2.ZERO
		if _cam != null:
			_cam.offset = Vector2.ZERO
		return
	_trauma = maxf(0.0, _trauma - decay * delta)
	_jitter_t += delta
	if _jitter_t >= 1.0 / maxf(jitter_hz, 1.0):
		_jitter_t = 0.0
		_jitter_target = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	_jitter = _jitter.lerp(_jitter_target, clampf(delta * jitter_follow, 0.0, 1.0))
	if _cam != null:
		_cam.offset = _jitter * max_offset * _trauma * _trauma
