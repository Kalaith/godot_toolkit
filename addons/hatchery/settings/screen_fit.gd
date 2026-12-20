extends RefCounted
## Picks the layout size so text keeps its pixel size and a bigger screen
## shows more room instead of bigger letters. Lifted from spiritwright.
## Games are designed and checked at `FULL` (1920x1080). `SMALLEST` is only a
## floor that keeps small windows readable, never a size to design for.
##   - `full` (1920x1080) and up: scaled so the layout is at least `full`
##     (a 4K screen doubles);
##   - between `smallest` and `full`: one layout unit per screen point, the
##     layout is the window;
##   - smaller than `smallest`: shrunk so the layout is still
##     `smallest`.
## A screen point is a physical pixel divided by the OS display scale
## (`DisplayServer.screen_get_scale`: Retina, Wayland, a browser's
## devicePixelRatio), so a high-density screen is not left with tiny text.
## Windows reports 1.0 there.
##
## The game's project.godot should use a `full`-sized viewport with
## `window/stretch/mode="canvas_items"` and `window/stretch/aspect="expand"`.
## Only `content_scale_size` is written: `content_scale_factor` stays free for
## the player's Interface size (`Display.set_ui_scale`), which multiplies on
## top. The fit allows for that factor, so a larger Interface size makes text
## bigger only while the layout keeps at least `smallest` of room; at the
## smallest window it has no further effect rather than cutting the edges off.
##
##     const ScreenFit = preload("res://addons/hatchery/settings/screen_fit.gd")
##     ScreenFit.watch(get_tree().root)                      # 16:9 games
##     ScreenFit.watch(get_tree().root, ScreenFit.FULL, Vector2(1280, 800))  # a 16:10 floor
##
## Layout code reads `ScreenFit.layout_size(self)` instead of a hardcoded
## size, and follows `resized` (or the window's `size_changed`) rather
## than reading the size once in `_ready`.

const FULL := Vector2(1920, 1080)
## The floor for small windows, not a design target. The only place it is written.
const SMALLEST := Vector2(1280, 720)
const META := "hatchery_screen_fit"


## Fits `window` now and again whenever its size or display scale changes.
## Calling it again replaces the earlier sizes rather than stacking a second
## watcher.
static func watch(window: Window, full: Vector2 = FULL, smallest: Vector2 = SMALLEST, use_density: bool = true) -> void:
	if window == null:
		return
	unwatch(window)
	var refit := func() -> void: fit(window, full, smallest, use_density)
	window.set_meta(META, refit)
	window.size_changed.connect(refit)
	if window.has_signal("dpi_changed"):
		window.connect("dpi_changed", refit)
	refit.call()


## Stops a `watch`; the layout size it last set stays.
static func unwatch(window: Window) -> void:
	if window == null or not window.has_meta(META):
		return
	var refit: Callable = window.get_meta(META)
	if window.size_changed.is_connected(refit):
		window.size_changed.disconnect(refit)
	if window.has_signal("dpi_changed") and window.is_connected("dpi_changed", refit):
		window.disconnect("dpi_changed", refit)
	window.remove_meta(META)


## Sets `window.content_scale_size` for its current size, once.
static func fit(window: Window, full: Vector2 = FULL, smallest: Vector2 = SMALLEST, use_density: bool = true) -> void:
	if window == null:
		return
	var density: float = screen_density(window) if use_density else 1.0
	var layout: Vector2i = scale_size_for(Vector2(window.size), window.content_scale_factor, full, smallest, density)
	if layout != Vector2i.ZERO and window.content_scale_size != layout:
		window.content_scale_size = layout


## The layout size for a window `pixels` big on a screen whose display scale
## is `density`. Zero when the window has no area (minimised).
static func layout_for(pixels: Vector2, full: Vector2 = FULL, smallest: Vector2 = SMALLEST, density: float = 1.0) -> Vector2i:
	if pixels.x <= 0.0 or pixels.y <= 0.0 or full.x <= 0.0 or full.y <= 0.0 or smallest.x <= 0.0 or smallest.y <= 0.0:
		return Vector2i.ZERO
	var points: Vector2 = pixels / maxf(1.0, density if is_finite(density) else 1.0)
	var points_per_unit: float = 1.0
	if points.x >= full.x and points.y >= full.y:
		points_per_unit = minf(points.x / full.x, points.y / full.y)
	elif points.x < smallest.x or points.y < smallest.y:
		points_per_unit = minf(points.x / smallest.x, points.y / smallest.y)
	return Vector2i((points / points_per_unit).round())


## The `content_scale_size` for a window `pixels` big whose Interface size is
## `factor`: the layout `layout_for` picks for a screen `factor` times denser,
## multiplied back up by `factor`, so what the engine shows after the factor
## (the visible rect) is never smaller than `smallest`. At factor 1 it is
## `layout_for` itself.
static func scale_size_for(pixels: Vector2, factor: float, full: Vector2 = FULL, smallest: Vector2 = SMALLEST, density: float = 1.0) -> Vector2i:
	if not is_finite(factor) or factor <= 0.0:
		factor = 1.0
	var visible: Vector2i = layout_for(pixels / factor, full, smallest, density)
	return Vector2i((Vector2(visible) * factor).round())


## The OS display scale of the screen `window` is on, never below 1.
static func screen_density(window: Window) -> float:
	if DisplayServer.get_name() == "headless":
		return 1.0
	var screen: int = window.current_screen if window != null else DisplayServer.SCREEN_OF_MAIN_WINDOW
	var density: float = DisplayServer.screen_get_scale(screen)
	return maxf(1.0, density) if is_finite(density) else 1.0


## The size layout code should lay out in: the visible rect of `node`'s
## viewport, which already includes the Interface size factor.
static func layout_size(node: Node) -> Vector2:
	if node == null or not node.is_inside_tree():
		return SMALLEST
	return node.get_viewport().get_visible_rect().size


## Whether the layout has room for a wider arrangement (spiritwright widens
## its side panels from 1700 up).
static func is_wide(node: Node, threshold: float = 1700.0) -> bool:
	return layout_size(node).x >= threshold
