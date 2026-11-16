extends BoxContainer
## Short messages that show, hold and fade: "Saved", "A slime changed
## form". The game builds and styles each message (a label, a panel) and
## pushes it; this box keeps at most `max_shown`, drops the oldest first, and
## frees each one when its time is up. One at a time (`max_shown = 1`) is a
## notice line; more is a stack.
##
##     var toasts := Toasts.new()
##     toasts.seconds = 3.5
##     hud.add_child(toasts)
##     toasts.push(ui.label("Saved", 18))
##
## Time runs in `_process` (so it pauses with the tree when the box does);
## `step(delta)` drives it by hand.

## How long a message lives, fade included.
var seconds: float = 4.0
## The last part of `seconds`, over which it fades out.
var fade_seconds: float = 0.6
## Older messages are dropped as soon as there are more than this.
var max_shown: int = 1
## A message eases in over this long (0 shows it at once), sliding from
## `enter_offset` to where it belongs.
var enter_seconds: float = 0.0
var enter_offset: Vector2 = Vector2(0.0, 6.0)

var _ages: Dictionary = {}
var _lives: Dictionary = {}


func _init() -> void:
	vertical = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows `item` for `life` seconds (or `seconds`), and returns it.
func push(item: Control, life: float = -1.0) -> Control:
	add_child(item)
	_ages[item] = 0.0
	_lives[item] = seconds if life < 0.0 else life
	if enter_seconds > 0.0:
		item.offset_transform_enabled = true
		item.offset_transform_position = enter_offset
		item.modulate.a = 0.0
	while get_child_count() > maxi(max_shown, 1):
		_drop(get_child(0))
	return item


## The messages still showing, oldest first.
func shown() -> Array[Control]:
	var items: Array[Control] = []
	for child in get_children():
		if _ages.has(child):
			items.append(child)
	return items


func clear() -> void:
	for child in get_children():
		_drop(child)


func step(delta: float) -> void:
	for child in get_children():
		if not _ages.has(child):
			continue
		var item := child as Control
		var age: float = float(_ages[item]) + delta
		var life: float = float(_lives[item])
		_ages[item] = age
		if age >= life:
			_drop(item)
			continue
		var alpha: float = 1.0
		if fade_seconds > 0.0:
			alpha = clampf((life - age) / fade_seconds, 0.0, 1.0)
		if enter_seconds > 0.0:
			var entrance: float = clampf(age / enter_seconds, 0.0, 1.0)
			var eased: float = 1.0 - pow(1.0 - entrance, 3.0)
			item.offset_transform_position = enter_offset * (1.0 - eased)
			alpha = minf(alpha, entrance)
		item.modulate.a = alpha


func _process(delta: float) -> void:
	if not _ages.is_empty():
		step(delta)


func _drop(item: Node) -> void:
	_ages.erase(item)
	_lives.erase(item)
	if item.get_parent() == self:
		remove_child(item)
	item.queue_free()
