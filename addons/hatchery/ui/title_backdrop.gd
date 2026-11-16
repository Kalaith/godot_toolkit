extends RefCounted
## Painted title art kept apart from live text and controls: the image covers
## the screen and only the menu side is shaded, so the illustration keeps its
## light and colour. The game passes its own art.

const SHADE := Color(0.025, 0.03, 0.045)


## Adds a full-rect, click-through layer under `host` holding `image` and the
## shade; `menu_on_right` darkens the right side instead of the left.
static func mount(host: Control, image: Texture2D, menu_on_right: bool = false, shade: Color = SHADE) -> Control:
	var layer := Control.new()
	layer.name = "TitleBackdrop"
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(layer)
	var art := TextureRect.new()
	art.texture = image
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(art)
	var shade_rect := TextureRect.new()
	shade_rect.texture = shade_texture(menu_on_right, shade)
	shade_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(shade_rect)
	return layer


## A horizontal gradient, darkest on the menu side and clear by the far edge.
static func shade_texture(menu_on_right: bool = false, shade: Color = SHADE) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.38, 0.62, 1.0])
	gradient.colors = PackedColorArray([
		Color(shade, 0.78), Color(shade, 0.60), Color(shade, 0.10), Color(shade, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(1, 0) if menu_on_right else Vector2.ZERO
	texture.fill_to = Vector2.ZERO if menu_on_right else Vector2(1, 0)
	return texture
