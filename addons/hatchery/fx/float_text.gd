extends RefCounted
## Words and numbers that rise from a spot and fade: "-12", "+1 core",
## "now Frost!". Drawn by the owning CanvasItem in its `_draw`, so they sit in
## the same space (and shake) as whatever they float over.
##
##     var floats := FloatText.new()
##     floats.rise = 26.0
##     func _process(delta): floats.step(delta); queue_redraw()
##     func _draw(): floats.draw(self)
##     floats.add(unit_head, "-12", Color.RED, unit.id)
##
## Each text is centred on its spot, which is its baseline.

## Seconds a text lives.
var life: float = 1.0
## The last part of `life` over which it fades out; below 0 fades all along.
var fade: float = -1.0
## Pixels per second it rises.
var rise: float = 30.0
var font: Font = null
var font_size: int = 20
## 0 draws no outline. The outline's alpha is scaled with the text's fade.
var outline_size: int = 0
var outline_color: Color = Color(0.0, 0.0, 0.0, 1.0)
## Callable(Vector2) -> Vector2 from the spot given to `add` to canvas
## space, read at every draw (a camera or a world-to-screen map). Empty draws
## the spot as given.
var to_screen: Callable = Callable()
## {at, text, color, key, age}, oldest first.
var items: Array[Dictionary] = []


func add(at: Vector2, text: String, color: Color, key: Variant = null) -> void:
	items.append({"at": at, "text": text, "color": color, "key": key, "age": 0.0})


## How many texts with `key` appeared in the last `within` seconds (to stack
## a new one above them).
func recent(key: Variant, within: float) -> int:
	var count: int = 0
	for item in items:
		if item.key == key and float(item.age) < within:
			count += 1
	return count


func step(delta: float) -> void:
	for item in items:
		item.age = float(item.age) + delta
	items = items.filter(func(item: Dictionary) -> bool: return float(item.age) < life)


func clear() -> void:
	items.clear()


func is_empty() -> bool:
	return items.is_empty()


## How opaque a text of this age is.
func alpha(age: float) -> float:
	var span: float = life if fade < 0.0 else fade
	if span <= 0.0:
		return 1.0 if age < life else 0.0
	return clampf((life - age) / span, 0.0, 1.0)


func draw(canvas: CanvasItem) -> void:
	var face: Font = font if font != null else ThemeDB.fallback_font
	for item in items:
		var age: float = float(item.age)
		var opacity: float = alpha(age)
		var spot: Vector2 = item.at
		if to_screen.is_valid():
			spot = to_screen.call(spot)
		var text: String = item.text
		var width: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var pos: Vector2 = spot + Vector2(-width * 0.5, -age * rise)
		if outline_size > 0:
			canvas.draw_string_outline(face, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_size, Color(outline_color, outline_color.a * opacity))
		var color: Color = item.color
		canvas.draw_string(face, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, color.a * opacity))
