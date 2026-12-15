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

class_name ScreenShake

@export var max_offset := 26.0
@export var decay := 5.5
## Shake "pixels" available per second of real time.
@export var budget_per_second := 26.0
## Largest single request that is honoured.
@export var max_single_request := 18.0

var _trauma := 0.0
var _fill := 0.0
var _cam: Camera2D = null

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
		if _cam != null:
			_cam.offset = Vector2.ZERO
		return
	_trauma = maxf(0.0, _trauma - decay * delta)
	var strength := _trauma * _trauma
	if _cam != null:
		_cam.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * max_offset * strength
