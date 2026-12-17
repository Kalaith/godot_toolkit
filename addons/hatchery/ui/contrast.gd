extends RefCounted
## Whether text can be read off what it is drawn on: the WCAG contrast ratio
## (1.0 for two equal colours, 21.0 for black on white), measured rather than
## judged by eye on the author's monitor. Ported from macroquad-toolkit's
## `ui::contrast`.
##
## WCAG asks 4.5:1 of body text and allows 3.0:1 for large text (18pt, which
## is 24 px, and up). Below 3:1 many players cannot read it at all, so
## `LARGE` is the floor treated as a defect and `BODY` is what small text
## should reach.
##
## A colour with alpha below 1 is composited over its background first: a 60%
## white on near-black is grey, and measuring it as white would flatter every
## dimmed label.
##
##     if not Contrast.passes(palette.muted, palette.panel, palette.body_size):
##         push_warning("muted text is hard to read")
##     fill = Contrast.darken_until(fill, palette.text, 16)

const BODY: float = 4.5
const LARGE: float = 3.0
## Font size in pixels from which text counts as large (18pt at 96 dpi).
const LARGE_TEXT_PX: int = 24


## The ratio text of `font_size` pixels needs.
static func required(font_size: int) -> float:
	return LARGE if font_size >= LARGE_TEXT_PX else BODY


## Relative luminance as WCAG defines it: channels linearised from sRGB,
## then weighted by each primary's share (not a plain average, which
## overstates blue twelvefold).
static func luminance(color: Color) -> float:
	return 0.2126 * _linear(color.r) + 0.7152 * _linear(color.g) + 0.0722 * _linear(color.b)


## `over` composited onto `under` by `over`'s alpha, opaque.
static func flatten(over: Color, under: Color) -> Color:
	var a: float = clampf(over.a, 0.0, 1.0)
	return Color(over.r * a + under.r * (1.0 - a), over.g * a + under.g * (1.0 - a), over.b * a + under.b * (1.0 - a), 1.0)


## Contrast between `foreground` (composited first) and `background`, 1..21.
## The background's own alpha is ignored: something unknown is behind it.
static func ratio(foreground: Color, background: Color) -> float:
	var fg: float = luminance(flatten(foreground, background))
	var bg: float = luminance(background)
	return (maxf(fg, bg) + 0.05) / (minf(fg, bg) + 0.05)


static func passes(foreground: Color, background: Color, font_size: int) -> bool:
	return ratio(foreground, background) >= required(font_size)


## `background` darkened only as far as `foreground` needs to read off it
## (unchanged when it already does), in 32 steps toward black, so a pairing
## that can never pass stops at black instead of looping.
static func darken_until(background: Color, foreground: Color, font_size: int) -> Color:
	var need: float = required(font_size)
	if ratio(foreground, background) >= need:
		return background
	var best: Color = background
	for step in range(1, 33):
		var factor: float = 1.0 - float(step) / 32.0
		best = Color(background.r * factor, background.g * factor, background.b * factor, background.a)
		if ratio(foreground, best) >= need:
			break
	return best


## One line per pair in `pairs` ([name, foreground, background, font_size])
## below what its size needs, e.g. "muted on panel 2.9:1, needs 4.5:1".
static func problems(pairs: Array) -> Array[String]:
	var found: Array[String] = []
	for pair: Array in pairs:
		var value: float = ratio(pair[1], pair[2])
		var need: float = required(int(pair[3]))
		if value < need:
			found.append("%s %.1f:1, needs %.1f:1" % [pair[0], value, need])
	return found


static func _linear(channel: float) -> float:
	var c: float = clampf(channel, 0.0, 1.0)
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)
