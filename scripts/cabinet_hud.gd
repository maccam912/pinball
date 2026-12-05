extends Control

const Face = preload("res://fonts/YoungSerif-Regular.ttf")
const Type = preload("res://fonts/CourierPrime-Regular.ttf")
const Display = preload("res://fonts/VT323-Regular.ttf")
const Backglass = preload("res://scripts/backglass.gd")
const Red = preload("res://art/cabinet/red_cap.webp")
const Honey = preload("res://art/cabinet/honey_cap.webp")
const Green = preload("res://art/cabinet/green_cap.webp")
const DEEP := Color("#081114")
const IVORY := Color("#f9ebc7")
const RED := Color("#8c352f")
const PAPER := Color("#f0dfb5")
const RULE_INK := Color("#403125")

var game
var sheet := ""
var sound_on := true
var haptics_on := true
var target_fps := 120
var learned_sides := 0
var coach_age := -1.0
var safe_top := 0.0
var safe_bottom := 0.0
var _last_draw_state: Array = []
var _last_match := 0
var _reel_from := 0
var _reel_change_time := 0.0
var _reel_duration := 0.1
var _was_matching := false

func _unit() -> float:
	return minf(size.x / 540.0, size.y / 820.0)

func _origin() -> Vector2:
	return Vector2((size.x - 540.0 * _unit()) * 0.5, safe_top)

func _height() -> float:
	return (size.y - safe_top - safe_bottom) / _unit()

func _text(font: Font, s: String, x: float, y: float, px: int, color: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, Vector2(x,y), s, align, width, px, color)

func _box(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x,y,w,h), c)

func _line(a: Vector2, b: Vector2, color: Color, weight := 1.0) -> void:
	draw_line(a,b,color,weight,true)

func _screw(x: float,y: float,r := 3.0) -> void:
	var at := Vector2(x,y)
	draw_circle(at+Vector2(0,1),r+1,DEEP,true,-1,true)
	draw_circle(at,r,Color("#888f80"),true,-1,true)
	draw_arc(at,r-0.7,PI,TAU,12,Color("#c8ccb0"),1,true)
	_line(at+Vector2(-r*.45,r*.45),at+Vector2(r*.45,-r*.45),DEEP,1.4)

# Godot retains canvas draw commands. Redraw moving glass only while lamps or
# reels are changing, independently of the ball's render cadence.
func refresh() -> void:
	var matching: bool = game.state in ["match","over"]
	if matching:
		if not _was_matching:
			_reel_from = game.match_number
			_last_match = game.match_number
			_reel_change_time = game.time
		elif game.match_number != _last_match:
			_reel_duration = clampf((game.time-_reel_change_time)*.8,.04,.21)
			_reel_from = _last_match
			_last_match = game.match_number
			_reel_change_time = game.time
	_was_matching = matching
	var blink := int(game.time*6) if game.multiball or game.state in ["attract","match","over"] else 0
	var frame := [game.state,game.score,game.best,game.ball_number,game.credits,game.targets,
		game.rollover_mask,game.bonus_multiplier,game.last_bonus,game.match_number,game.match_won,
		game.multiball,game.message if game.message_left > 0 else "",ceili(game.save_left),
		game.charging,game.auto_serving,roundi(game.charge*100),sheet,sound_on,haptics_on,target_fps,
		_coach_prompt(),roundi(_reel_progress()*20) if matching else 0,blink,safe_top,safe_bottom,size]
	if frame != _last_draw_state:
		_last_draw_state = frame
		queue_redraw()

func _reel_progress() -> float:
	var travel := clampf((game.time-_reel_change_time)/_reel_duration,0.0,1.0)
	return smoothstep(0.0,1.0,travel)

func _draw() -> void:
	if game == null or size.y < 20:
		return
	draw_set_transform(_origin(),0.0,Vector2.ONE*_unit())
	var h := _height()
	Backglass.draw(self,game,sheet != "",_coach_prompt(),_reel_from,_reel_progress())
	if game.state == "ready" and not game.auto_serving:
		_draw_plunger(h)
	elif game.state == "live":
		_draw_nudge(h)
	if sheet != "":
		_draw_sheet(h)

func _coach_alpha() -> float:
	if coach_age < 0.0 or learned_sides == 3 or game.state not in ["ready","live"]:
		return 0.0
	return smoothstep(1.35,2.0,coach_age) * (1.0-smoothstep(6.2,7.3,coach_age))

func _coach_prompt() -> String:
	if _coach_alpha() < .4:
		return ""
	if learned_sides == 1:
		return "TAP RIGHT HALF TO FLIP"
	if learned_sides == 2:
		return "TAP LEFT HALF TO FLIP"
	return "TAP EACH HALF TO FLIP"

func _draw_plunger(h: float) -> void:
	# Chrome barrel and red pull knob mount directly below the shooter lane.
	var top := h-44.0
	var y: float = top+3+6*game.charge
	_box(487,top+1,25,7,Color("#334145"))
	_box(489,top+2,21,2,Color("#c2c9c1"))
	_box(495,top+7,9,y-top+1,Color("#68797a"))
	_box(497,top+7,2,y-top+1,Color("#e0e2d5"))
	draw_texture_rect(Red,Rect2(482,y,35,35),false)

func _draw_nudge(h: float) -> void:
	var top := h-42.0
	draw_texture_rect(Honey,Rect2(252,top,36,36),false)
	for side in [-1,1]:
		var x: float = 270+side*23
		var center := top+18
		draw_polyline(PackedVector2Array([Vector2(x,center-5),Vector2(x+side*4,center),Vector2(x,center+5)]),Color("#ac8d61"),1.6,true)

func _sheet_top(h: float) -> float:
	return (h-548)*0.5

func _draw_sheet(h: float) -> void:
	_box(0,0,540,h,Color(0.01,0.026,0.031,0.78))
	var y := _sheet_top(h)
	var corners := PackedVector2Array([Vector2(33,y),Vector2(507,y),Vector2(520,y+13),Vector2(520,y+535),Vector2(507,y+548),Vector2(33,y+548),Vector2(20,y+535),Vector2(20,y+13)])
	draw_colored_polygon(corners,PAPER)
	corners.append(corners[0])
	draw_polyline(corners,Color("#ab8b61"),3,true)
	draw_rect(Rect2(31,y+11,478,526),RED,false,1.1)
	for x in [42,498]:
		for yy in [y+21,y+527]:
			_screw(x,yy,3.1)
	_text(Type,"NORTHLINE RAILWAY   ★   AMUSEMENTS",50,y+39,15,RED,440,HORIZONTAL_ALIGNMENT_CENTER)
	_text(Face,"Rules of play" if sheet=="rules" else "Operator’s card",40,y+91,38,RULE_INK,460,HORIZONTAL_ALIGNMENT_CENTER)
	_line(Vector2(56,y+105),Vector2(484,y+105),RED,2)
	_line(Vector2(82,y+110),Vector2(458,y+110),RED)
	if sheet=="rules":
		_row(y+117,"Flip & nudge","Hold either half to cradle. Three quick nudges with the amber button tilt.")
		_row(y+174,"Plunger & save","Tap red to plunge, or hold for power. Save lasts 12 seconds after lane exit.")
		_row(y+231,"Lane rollovers","Light all three for +1× ball bonus and an 8-second save. Flip to shift lit lanes.")
		_row(y+288,"Signal targets","Clear all three on the left. Eight spinner turns light one outstanding signal.")
		_row(y+345,"Buffer stop","Drive the captive ball into its stop for 750 points and 250 toward the ball bonus.")
		_row(y+402,"Midnight Express","Shoot the lit ramp for three balls. Repeat for jackpots while two or more survive.")
	else:
		_option(y+125,"Cabinet sound", "ON" if sound_on else "OFF",sound_on)
		_option(y+190,"Cabinet vibration", "ON" if haptics_on else "OFF",haptics_on)
		_option(y+255,"Frame rate",str(target_fps)+" FPS",target_fps==120)
		_option(y+320,"Rules of play","READ",true)
		_text(Type,"HIGH SCORE   %s" % game.format_score(game.best),50,y+435,20,RED,440,HORIZONTAL_ALIGNMENT_CENTER)
	_line(Vector2(58,y+462),Vector2(482,y+462),RED)
	draw_texture_rect(Green,Rect2(125,y+477,43,43),false)
	var exit_text := "Back to cabinet" if sheet=="rules" else ("Resume play" if game.state not in ["attract","over"] else "Return to table")
	_text(Face,exit_text,177,y+506,22,RULE_INK,252,HORIZONTAL_ALIGNMENT_LEFT)

func _row(y: float,title: String,body: String) -> void:
	_text(Face,title,56,y+18,19,RED)
	draw_multiline_string(Type,Vector2(56,y+36),body,HORIZONTAL_ALIGNMENT_LEFT,435,15,-1,RULE_INK)

func _option(y: float,title: String,value: String,on: bool) -> void:
	_text(Face,title,57,y+33,24,RULE_INK)
	_text(Display,value,327,y+34,25,RED,95,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_texture_rect(Green if on else Red,Rect2(437,y+4,40,40),false)
	_line(Vector2(57,y+53),Vector2(482,y+53),Color("#baab86"))

func hit_test(pos: Vector2) -> String:
	var p := (pos-_origin()) / _unit()
	var h := _height()
	if p.x < 0 or p.x > 540:
		if sheet != "":
			return "close"
		if p.y >= Backglass.HEIGHT and game.state in ["ready","live"]:
			return "left" if p.x < 0 else "right"
		return ""
	if sheet != "":
		var rel := p.y-_sheet_top(h)
		if p.x < 20 or p.x > 520 or rel < 0 or rel > 548:
			return "close"
		if rel >= 460:
			return "close"
		if sheet == "menu" and p.x >= 42 and p.x <= 498:
			for i in 4:
				var y := 125.0+i*65
				if rel >= y and rel <= y+52:
					return ["sound","haptics","fps","rules"][i]
		return "none"
	if p.y < 0 or p.y > h:
		return "none"
	if p.y < 66 and p.x >= 474:
		return "menu"
	if game.state in ["attract","over"] and p.y >= 66 and p.y <= Backglass.HEIGHT and p.x <= 242:
		return "start"
	if game.state == "attract" and p.y < 66 and p.x >= 207 and p.x < 474:
		return "start"
	if p.y < Backglass.HEIGHT:
		return "none"
	if p.y >= h-56:
		if game.state == "ready" and not game.auto_serving and p.x >= 460:
			return "plunger"
		if game.state == "live" and p.x >= 234 and p.x <= 306:
			return "nudge"
	return "left" if p.x < 270 else "right"
