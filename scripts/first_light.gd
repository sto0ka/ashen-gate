extends Node

## A chapter's first seconds are drawn with the engine's stand-in shaders while the
## real ones are still being made. On some graphics drivers those leave a few pixels
## far too bright, and the glow blows each of them up into a ball of light. So the
## glow stays off until the real shaders are there, and then comes up gently.

const RISE := .8
const LIMIT := 12.0  # the glow comes back by then, whatever happens

var env: Environment

var _full := 0.0
var _frames := 0
var _waited := 0.0
var _task := -1
var _stale := false  # the waiting job belongs to the chapter before


func _init(environment: Environment) -> void:
	env = environment
	process_mode = Node.PROCESS_MODE_ALWAYS  # the title page and a pause must not hold it up


func _ready() -> void:
	set_process(false)


## Call after a chapter is built and its light is set.
func arrive() -> void:
	if not is_processing():
		_full = env.glow_intensity
	env.glow_enabled = false
	_frames = 0
	_stale = _task >= 0
	_waited = 0.0
	set_process(true)


func is_settled() -> bool:
	return not is_processing()


func _process(delta: float) -> void:
	if not env.glow_enabled:
		_waited += delta
		if not _shaders_ready() and _waited < LIMIT:
			return
		env.glow_intensity = 0.0
		env.glow_enabled = true
	env.glow_intensity = move_toward(env.glow_intensity, _full, _full * minf(delta, .1) / RISE)
	if is_equal_approx(env.glow_intensity, _full):
		env.glow_intensity = _full
		set_process(false)


## The engine makes its shaders as low-priority jobs, first come, first served. An empty
## job queued behind them is done when they are.
func _shaders_ready() -> bool:
	_frames += 1
	if _frames < 3:  # the first pictures ask for the shaders
		return false
	if _task < 0:
		# A job of the engine's own: a lambda still waiting when the game is closed outlives
		# the scripts and crashes the exit.
		_task = WorkerThreadPool.add_task(Callable(Engine, "get_frames_drawn"), false, "first light")
		return false
	if not WorkerThreadPool.is_task_completed(_task):
		return false
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _stale:
		_stale = false
		return false
	return true
