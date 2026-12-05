class_name LampField
extends Node
## Lamp light and contact shade, painted top-down into two small textures that
## every table surface samples by world position. Lamp spill costs one texture
## read per pixel however many bulbs are lit, which suits phone GPUs better
## than one forward pass per light.

const TABLE := Vector2(560, 1000)
const LIGHT_SIZE := Vector2i(160, 286)
const SHADE_SIZE := Vector2i(320, 572)
## The light texture stores spill / RANGE so bright pools stay below 1.0.
const RANGE := 4.0

var light_viewport := SubViewport.new()
var shade_viewport := SubViewport.new()
## Each glow: {"pos": Vector2, "radius": float, "color": Color, "level": float}
var glows: Array[Dictionary] = []
## Each shade stamp: {"pos": Vector2, "radius": float, "strength": float}
var shades: Array[Dictionary] = []
var _light_painter := _Painter.new()
var _shade_painter := _Painter.new()
var _falloff: ImageTexture
var _soft: ImageTexture


class _Painter extends Node2D:
	var field: LampField
	var shade := false

	func _draw() -> void:
		if shade:
			field._paint_shade(self)
		else:
			field._paint_light(self)


func setup() -> void:
	_falloff = _radial(64, func(d: float) -> float:
		# A short bright core over a wide soft skirt, like a bulb under a clear insert.
		var window := pow(1.0 - d * d, 2.0)
		return window * (0.22 + 0.78 / (1.0 + 18.0 * d * d)))
	_soft = _radial(64, func(d: float) -> float:
		return pow(1.0 - d * d, 2.2))
	for config in [[light_viewport, _light_painter, LIGHT_SIZE, false], [shade_viewport, _shade_painter, SHADE_SIZE, true]]:
		var viewport: SubViewport = config[0]
		var painter: _Painter = config[1]
		viewport.size = config[2]
		viewport.disable_3d = true
		viewport.transparent_bg = true
		viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if config[3] else SubViewport.UPDATE_ALWAYS
		viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
		painter.field = self
		painter.shade = config[3]
		if not config[3]:
			var additive := CanvasItemMaterial.new()
			additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			painter.material = additive
		viewport.add_child(painter)
		add_child(viewport)


func light_texture() -> Texture2D:
	return light_viewport.get_texture()


func shade_texture() -> Texture2D:
	return shade_viewport.get_texture()


func add_glow(pos: Vector2, radius: float, color: Color) -> int:
	glows.append({"pos": pos, "radius": radius, "color": color, "level": 0.0})
	return glows.size() - 1


func add_shade(pos: Vector2, radius: float, strength: float) -> void:
	shades.append({"pos": pos, "radius": radius, "strength": strength})


## Lays soft shade stamps along a path so a rail or wall darkens the wood beside it.
func shade_path(points: PackedVector2Array, radius: float, strength: float, spacing := 3.0) -> void:
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var steps := maxi(1, ceili(a.distance_to(b) / spacing))
		for s in steps:
			add_shade(a.lerp(b, float(s) / steps), radius, strength)
	if not points.is_empty():
		add_shade(points[-1], radius, strength)


func set_level(index: int, level: float) -> void:
	glows[index].level = level


func refresh() -> void:
	_light_painter.queue_redraw()


func _paint_light(canvas: CanvasItem) -> void:
	var scale := Vector2(LIGHT_SIZE) / TABLE
	for glow in glows:
		var level: float = glow.level
		if level <= 0.002:
			continue
		var r: float = glow.radius
		var rect := Rect2((glow.pos - Vector2(r, r)) * scale, Vector2(r, r) * 2.0 * scale)
		var c: Color = glow.color * (level / RANGE)
		c.a = 1.0
		canvas.draw_texture_rect(_falloff, rect, false, c)


func _paint_shade(canvas: CanvasItem) -> void:
	var scale := Vector2(SHADE_SIZE) / TABLE
	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(SHADE_SIZE)), Color.WHITE)
	for stamp in shades:
		var r: float = stamp.radius
		var rect := Rect2((stamp.pos - Vector2(r, r)) * scale, Vector2(r, r) * 2.0 * scale)
		canvas.draw_texture_rect(_soft, rect, false, Color(0, 0, 0, stamp.strength))


static func _radial(size: int, curve: Callable) -> ImageTexture:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := size * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - half, y + 0.5 - half).length() / half
			var v := clampf(float(curve.call(minf(d, 1.0))), 0.0, 1.0) if d < 1.0 else 0.0
			image.set_pixel(x, y, Color(1, 1, 1, v))
	return ImageTexture.create_from_image(image)
