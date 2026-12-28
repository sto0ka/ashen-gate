extends Node

## Keeps the upscaled picture affordable. "75%" of a 1080p screen is more than twice
## the work of 75% of a window, so the picture is limited by the lines it draws.
## A machine that still can't keep up gets one step fewer, once, for the session.
## A full picture the game chose by itself is reported when it is too much. One the
## player chose is never touched.

signal too_slow

const LINES := 648.0
const FEWER := 540.0
const LOWEST := .42
const HIGHEST := .75
const SLOW := 28.0
const PATIENCE := 5.0

static var lines := LINES

var auto := false
var _slow := 0.0
var _rest := 4.0


static func scale_for(height: float) -> float:
	return clampf(lines / maxf(height, 1.0), LOWEST, HIGHEST)


static func apply(viewport: Viewport, upscale: bool) -> void:
	var wanted := scale_for(viewport.get_visible_rect().size.y if not viewport is Window else float((viewport as Window).size.y)) if upscale else 1.0
	# A new size rebuilds the render targets, so only when it matters.
	if absf(viewport.scaling_3d_scale - wanted) > .005:
		viewport.scaling_3d_scale = wanted


func _ready() -> void:
	get_viewport().size_changed.connect(func() -> void:
		if get_viewport().scaling_3d_scale < 1.0:
			apply(get_viewport(), true))


## Loading a chapter is slow on any machine: let it settle first.
func rest() -> void:
	_rest = 4.0
	_slow = 0.0


func _process(delta: float) -> void:
	watch(delta, Engine.get_frames_per_second(), get_window().has_focus())


func watch(delta: float, rate: float, looking: bool) -> void:
	var full := get_viewport().scaling_3d_scale >= 1.0
	if (full and not auto) or (not full and lines == FEWER):
		return
	if not looking or _rest > 0.0:
		_rest = maxf(0.0, _rest - delta)
		_slow = 0.0
		return
	_slow = _slow + delta if rate < SLOW else 0.0
	if _slow > PATIENCE:
		if full:
			rest()
			too_slow.emit()
			return
		lines = FEWER
		apply(get_viewport(), true)
