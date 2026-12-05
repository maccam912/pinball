extends RefCounted
## Painted glass, engraved metal and phosphor dots share a single 540-unit backbox.

const Glass = preload("res://art/backglass/backbox.svg")
const DigitStrip = preload("res://art/backglass/score_digits.svg")
const Readout = preload("res://fonts/plex_mono.ttf")
const SWITCH_INK := Color("#481b25")
const SWITCH_IVORY := Color("#fff2ca")
const READOUT_INK := Color("#f7dfb4")
const CHASE_BULBS := [
	Vector2(479, 10), Vector2(488, 6), Vector2(522, 6), Vector2(531, 10),
	Vector2(531, 59), Vector2(522, 63), Vector2(488, 63), Vector2(479, 59)
]


static func draw(hud: Control, game, menu_open: bool) -> void:
	hud.draw_texture_rect(Glass, Rect2(0, 0, 540, 94), false)
	var value: int = maxi(0, game.score) % 100000000
	var digits := "%08d" % value
	var first := 8 - maxi(2, str(value).length())
	var x := 241.0
	for index in 8:
		var digit := digits.unicode_at(index) - 48
		var color := Color(1.0, 0.79, 0.65, 0.22) if index < first else Color.WHITE
		hud.draw_texture_rect_region(DigitStrip, Rect2(x, 21, 24, 28), Rect2(digit * 72, 0, 72, 84), color)
		x += 24.0
	var ball := "%d / 3" % game.ball_number if game.ball_number > 0 else "– / 3"
	_value(hud, ball, 68, 61)
	_value(hud, game.format_score(game.best), 238, 135)
	_value(hud, "%02d" % game.credits, 462, 60)
	var icon_menu: bool = menu_open or game.state in ["attract", "over"]
	if icon_menu:
		for offset in [-5.0, 0.0, 5.0]:
			_switch_mark(hud, Vector2(498.4, 35.5 + offset), Vector2(511.6, 35.5 + offset), 2.1)
	else:
		_switch_mark(hud, Vector2(501.5, 29.4), Vector2(501.5, 41.7), 2.8)
		_switch_mark(hud, Vector2(508.5, 29.4), Vector2(508.5, 41.7), 2.8)
	if game.state in ["attract", "over", "match"] or game.multiball:
		var phase := int(float(game.time) * (7.0 if game.multiball else 3.4)) % CHASE_BULBS.size()
		for index in [phase, (phase + 4) % CHASE_BULBS.size()]:
			hud.draw_circle(CHASE_BULBS[index], 2.6, Color(1.0, 0.62, 0.30, 0.19), true, -1.0, true)
			hud.draw_circle(CHASE_BULBS[index], 1.4, Color("#ffdfa2"), true, -1.0, true)


static func _value(hud: Control, text: String, x: float, width: float) -> void:
	hud.draw_string(Readout, Vector2(x, 84.5), text, HORIZONTAL_ALIGNMENT_CENTER, width, 13, READOUT_INK)


static func _switch_mark(hud: Control, a: Vector2, b: Vector2, weight: float) -> void:
	hud.draw_line(a + Vector2.DOWN, b + Vector2.DOWN, SWITCH_INK, weight + 0.7, true)
	hud.draw_line(a, b, SWITCH_IVORY, weight, true)
