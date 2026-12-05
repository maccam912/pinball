extends Control

const Face = preload("res://fonts/YoungSerif-Regular.ttf")
const Type = preload("res://fonts/CourierPrime-Regular.ttf")
const Display = preload("res://fonts/VT323-Regular.ttf")
const Backglass = preload("res://scripts/backglass.gd")
const Coin = preload("res://art/cabinet/coin_slot.webp")
const Red = preload("res://art/cabinet/red_cap.webp")
const Honey = preload("res://art/cabinet/honey_cap.webp")
const Green = preload("res://art/cabinet/green_cap.webp")
const INK := Color("#151f22")
const DEEP := Color("#081114")
const IVORY := Color("#f9ebc7")
const GOLD := Color("#f4bc6d")
const MINT := Color("#93efc7")
const RED := Color("#8c352f")
const PAPER := Color("#f0dfb5")
const RULE_INK := Color("#403125")
const LINE := Color("#6c6e62")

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

func _bulb(at: Vector2, color: Color, on: bool, radius: float) -> void:
	draw_circle(at,radius+1.3,Color("#13140f"),true,-1,true)
	draw_circle(at,radius,color if on else color.darkened(.76),true,-1,true)
	if on:
		draw_circle(at-Vector2.ONE*radius*.24,radius*.39,IVORY,true,-1,true)

func _stamped(s: String,x: float,base: float,px: int,width: float,font: Font=Face) -> void:
	_text(font,s,x+1,base+1.5,px,DEEP,width,HORIZONTAL_ALIGNMENT_CENTER)
	_text(font,s,x,base,px,IVORY,width,HORIZONTAL_ALIGNMENT_CENTER)

# Godot retains canvas draw commands. Rebuild only when a visible state changes.
func refresh() -> void:
	var blink := int(game.time * 6.0)
	var frame := [game.state,game.score,game.best,game.ball_number,game.credits,game.targets,game.bonus,game.last_bonus,game.match_number,game.match_won,game.multiball,game.jackpots,game.message if game.message_left > 0 else "",ceili(game.save_left),game.charging,roundi(game.charge*100),sheet,sound_on,haptics_on,target_fps,learned_sides,roundi(_coach_alpha()*16),blink if game.multiball or game.state in ["attract","match","over"] else 0,safe_top,safe_bottom,size]
	if frame != _last_draw_state:
		_last_draw_state = frame
		queue_redraw()

func _draw() -> void:
	if game == null or size.y < 20:
		return
	draw_set_transform(_origin(),0.0,Vector2.ONE*_unit())
	var h := _height()
	Backglass.draw(self, game, sheet != "")
	_footer(h)
	if sheet != "":
		_draw_sheet(h)
	else:
		_draw_coach(h)

func _coach_alpha() -> float:
	if coach_age < 0.0 or learned_sides == 3 or game.state not in ["ready","live"]:
		return 0.0
	return smoothstep(1.35,2.0,coach_age) * (1.0-smoothstep(6.2,7.3,coach_age))

func _draw_coach(h: float) -> void:
	var alpha := _coach_alpha()
	if alpha <= 0.0:
		return
	var y := h * .69
	for side in 2:
		if learned_sides & (1<<side):
			continue
		var x := 8.0 if side == 0 else 370.0
		var points := PackedVector2Array([Vector2(x,y),Vector2(x+153,y),Vector2(x+163,y+17),Vector2(x+153,y+35),Vector2(x,y+35)])
		draw_colored_polygon(points,Color(0.015,0.040,0.042,alpha*.83))
		_text(Type,"Tap %s to flip" % ("left" if side == 0 else "right"),x,y+23,15,Color(IVORY,alpha),156,HORIZONTAL_ALIGNMENT_CENTER)

func _footer(h: float) -> void:
	var y := h-84
	_box(0,y,540,84,Color("#172729"))
	_box(0,y,540,3,Color("#79847d"))
	_box(0,y+3,540,1,Color("#c9cbb1"))
	_box(0,y+5,540,3,Color("#344344"))
	_box(0,y+26,540,55,Color("#182224"))
	_box(0,h-4,540,4,Color("#101819"))
	for x in [9,531]:
		_screw(x,y+52,2.6)
	var legend := ""
	match game.state:
		"attract":
			legend = "THREE BALLS   •   UNLIMITED QUARTERS"
		"over":
			legend = "MATCH %02d   •   SCORE ENDS %02d   •   %s" % [game.match_number,game.score % 100,"FREE GAME" if game.match_won else ("HIGH SCORE" if game.new_record else "GAME OVER")]
		"ready":
			legend = game.message if game.message_left > 0 else "SKILL SHOT   •   RELEASE IN GREEN"
		"live":
			legend = game.message if game.message_left > 0 else game.mission()
		"bonus":
			legend = "END OF BALL %d   •   BONUS +%s" % [game.ball_number,game.format_score(game.last_bonus)]
		"tilt":
			legend = "TILT   •   FLIPPERS LOCKED"
		"match":
			legend = "MATCH THE LAST TWO SCORE DIGITS"
	_text(Display,legend,12,y+24,22,GOLD,516,HORIZONTAL_ALIGNMENT_CENTER)
	match game.state:
		"attract","over":
			draw_texture_rect(Coin,Rect2(45,y+27,64,53),false)
			_stamped("Play free credit" if game.credits > 0 else "Insert quarter",106,y+65,25,229)
			_line(Vector2(343,y+38),Vector2(343,y+73),LINE)
			draw_texture_rect(Green,Rect2(378,y+33,40,40),false)
			_stamped("Rules",414,y+62,20,82)
		"ready":
			draw_texture_rect(Red,Rect2(40,y+29,51,51),false)
			_stamped("Release" if game.charging else "Plunge",95,y+65,25,116)
			_spring(y,game.charge)
		"live":
			_text(Type,"SIGNALS",24,y+62,16,IVORY)
			for i in 3:
				_bulb(Vector2(105+i*23,y+57),MINT,bool(game.targets & (1<<i)),6)
			draw_texture_rect(Honey,Rect2(252,y+27,36,36),false)
			_text(Type,"NUDGE",228,y+76,15,IVORY,84,HORIZONTAL_ALIGNMENT_CENTER)
			if game.save_left > 0.0:
				_bulb(Vector2(380,y+55),MINT,true,5)
				_text(Display,"SAVE  %02d" % ceili(game.save_left),392,y+64,24,MINT)
			elif game.multiball:
				_text(Display,"JACKPOT",344,y+64,26,GOLD,165,HORIZONTAL_ALIGNMENT_RIGHT)
			else:
				_text(Type,"BONUS",335,y+63,16,IVORY)
				_text(Display,game.format_score(game.bonus),405,y+64,24,GOLD,102,HORIZONTAL_ALIGNMENT_RIGHT)
		"bonus","tilt","match":
			var caption := "Ball in trough"
			if game.state == "tilt":
				caption = "Tilt"
			elif game.state == "match":
				caption = "Match    %02d" % game.match_number
			_bulb(Vector2(118,y+54),GOLD,true,5)
			_bulb(Vector2(422,y+54),GOLD,true,5)
			_stamped(caption,124,y+66,29,292)

func _spring(y: float, power: float) -> void:
	var start := 233.0
	var end := 496.0
	var slider := lerpf(start,end,power)
	_box(start,y+52,end-start,9,DEEP)
	_box(start,y+54,end-start,3,Color("#7d8a8a"))
	_box(start,y+54,end-start,1,IVORY)
	var points := PackedVector2Array()
	for i in 35:
		points.append(Vector2(lerpf(slider,end,i/34.0),y+56+(5 if i%2==0 else -5)))
	draw_polyline(points,Color("#d5c19a"),2,true)
	var band_x: float = lerpf(start,end,game.SKILL_MIN)
	var band_end: float = lerpf(start,end,game.SKILL_MAX)
	_box(band_x,y+37,band_end-band_x,6,MINT)
	for i in 11:
		var x := lerpf(start,end,i/10.0)
		_line(Vector2(x,y+43),Vector2(x,y+47),GOLD)
	_line(Vector2(slider,y+44),Vector2(slider,y+66),Color("#ffac70"),3)
	_text(Display,"PULL",196,y+77,16,IVORY,75,HORIZONTAL_ALIGNMENT_CENTER)
	_text(Display,"%03d%%" % roundi(power*100),426,y+77,18,GOLD,78,HORIZONTAL_ALIGNMENT_RIGHT)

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
		_row(y+119,"Flippers","Hold either side to cradle. Tap both sides to raise both flippers.")
		_row(y+186,"Plunger","Tap for a standard shot. Hold and release in the green band for a skill shot.")
		_row(y+253,"Nudge","Tap the small center button. Three quick nudges tilt the machine.")
		_row(y+320,"Signals","Light the three left targets. Eight spinner turns clear one signal.")
		_row(y+387,"Midnight Express","Shoot the lit ramp for three balls. Repeat during multiball for jackpots.")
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
	_text(Face,title,56,y+23,21,RED)
	draw_multiline_string(Type,Vector2(56,y+43),body,HORIZONTAL_ALIGNMENT_LEFT,435,16,-1,RULE_INK)

func _option(y: float,title: String,value: String,on: bool) -> void:
	_text(Face,title,57,y+33,24,RULE_INK)
	_text(Type,value,327,y+32,18,RED,95,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_texture_rect(Green if on else Red,Rect2(437,y+4,40,40),false)
	_line(Vector2(57,y+53),Vector2(482,y+53),Color("#baab86"))

func hit_test(pos: Vector2) -> String:
	var p := (pos-_origin()) / _unit()
	var h := _height()
	if p.x < 0 or p.x > 540:
		if sheet != "":
			return "close"
		if p.y >= 94 and game.state in ["ready","live"]:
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
	if p.y < 66 and p.x >= 475:
		return "menu"
	if p.y >= h-58:
		match game.state:
			"attract","over":
				return "start" if p.x <= 350 else "rules"
			"ready":
				return "plunger"
			"live":
				if p.x >= 234 and p.x <= 306:
					return "nudge"
	if p.y < 94 or p.y < 0 or p.y > h:
		return "none"
	return "left" if p.x < 270 else "right"
