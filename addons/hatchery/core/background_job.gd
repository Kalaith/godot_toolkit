extends RefCounted
## Runs one long piece of work without freezing the game: on a worker thread, or
## a little every frame where there are none (browsers), with one budget shared by
## every job. The work is any object with `step() -> bool` (a millisecond or so;
## true once finished) and a `result`. It must touch no nodes.
##
##     var work := BackgroundJob.new()
##     work.start(SculptJob.new(kaiju))
##     func _process(_delta: float) -> void:
##         if work.poll():
##             _show(work.take())
##     func _exit_tree() -> void:
##         work.stop()

## Without threads, the microseconds of each frame that jobs may take together.
const SHARE: int = 10000

static var threaded: bool = OS.has_feature("threads")
static var _frame: int = -1
static var _spent: int = 0

var _job: RefCounted
var _task: int = -1
var _finished: bool = false


func start(job: RefCounted) -> void:
	stop()
	_job = job
	_finished = false
	if threaded:
		_task = WorkerThreadPool.add_task(_run.bind(job))


## Whether there is work under way, or finished and not yet taken.
func is_busy() -> bool:
	return _job != null


## Call every frame: true once the result is ready to `take`. `share` is this
## frame's budget in microseconds when there are no threads.
func poll(share: int = SHARE) -> bool:
	if _job == null:
		return false
	if _task != -1:
		if not WorkerThreadPool.is_task_completed(_task):
			return false
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_finished = true
	if not _finished:
		_finished = _work(share)
	return _finished


## The finished job's result; ready for the next job after this.
func take() -> Variant:
	var result: Variant = _job.result
	_job = null
	return result


## Waits for a thread still at work and drops its result. Call it from
## `_exit_tree`.
func stop() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_job = null


static func _run(job: RefCounted) -> void:
	while not job.step():
		pass


func _work(share: int) -> bool:
	if _frame != Engine.get_process_frames():
		_frame = Engine.get_process_frames()
		_spent = 0
	while _spent < share:
		var began: int = Time.get_ticks_usec()
		var finished: bool = _job.step()
		_spent += Time.get_ticks_usec() - began
		if finished:
			return true
	return false
