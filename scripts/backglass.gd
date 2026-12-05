extends RefCounted
## The painted glass and the two dot-matrix windows occupy the back of the cabinet.

const HEIGHT := 120.0
const Glass = preload("res://art/backglass/backbox.svg")
const MessageGlass = preload("res://art/backglass/message_glass.svg")
const DigitStrip = preload("res://art/backglass/score_digits.svg")
const MatrixType = preload("res://art/backglass/matrix_type.svg")
const Readout = preload("res://fonts/plex_mono.ttf")
const Coin = preload("res://art/cabinet/coin_slot.webp")
const GLYPHS := " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+-/!.,%:>"
const AMBER := Color("#ffbf6c")
const MINT := Color("#a1f9b9")
const RUBY := Color("#ff7959")
const CHASE_BULBS := [
	Vector2(479,10),Vector2(488,6),Vector2(522,6),Vector2(531,10),
	Vector2(531,59),Vector2(522,63),Vector2(488,63),Vector2(479,59)
]

static func draw(hud: Control, game, menu_open: bool, coach: String, reel_from: int, reel_progress: float) -> void:
	var density := Glass.get_width() / 540.0
	hud.draw_texture_rect_region(Glass,Rect2(0,0,540,66),Rect2(0,0,540*density,66*density))
	hud.draw_texture_rect(MessageGlass,Rect2(0,66,540,31),false)
	hud.draw_texture_rect_region(Glass,Rect2(0,97,540,23),Rect2(0,67*density,540*density,27*density))
	var final_score: bool = game.state == "over" and game.match_reveal_age >= 4.5 and fposmod(game.match_reveal_age-4.5,8.0) < 3.5
	if final_score:
		_score_board(hud,game.score)
		_legend(hud,"FINAL SCORE")
	elif game.state in ["match","over"]:
		_match_board(hud, game, reel_from, reel_progress)
	else:
		_score_board(hud,game.score)
	_marquee(hud,game,coach,final_score)
	_value(hud,"%d / 3" % game.ball_number if game.ball_number > 0 else "– / 3",68,61)
	_value(hud,game.format_score(game.best),238,135)
	_value(hud,"%02d" % game.credits,462,60)
	if menu_open or game.state in ["attract","over"]:
		for dy in [-5.0,0.0,5.0]:
			_mark(hud,Vector2(498,35.5+dy),Vector2(512,35.5+dy))
	else:
		_mark(hud,Vector2(501.5,29),Vector2(501.5,42))
		_mark(hud,Vector2(508.5,29),Vector2(508.5,42))
	if game.state in ["attract","over","match"] or game.multiball:
		var phase := int(game.time*5.0) % CHASE_BULBS.size()
		for index in [phase,(phase+4) % CHASE_BULBS.size()]:
			hud.draw_circle(CHASE_BULBS[index],1.8,AMBER,true,-1,true)

static func _score_board(hud: Control, value: int) -> void:
	var digits := "%08d" % (maxi(0,value) % 100000000)
	var first := 8-maxi(2,str(value).length())
	for i in 8:
		var ink := Color(1.0,0.79,0.65,0.17) if i < first else Color.WHITE
		_digit(hud,Rect2(241+i*24,21,24,28),digits.unicode_at(i)-48,ink)

static func _match_board(hud: Control, game, old: int, progress: float) -> void:
	# Replace the score legend while these same lamps are serving the match relay.
	_legend(hud,"MATCH DRAW")
	_matrix(hud,"SCORE ENDS",Rect2(217,15,104,12),1.5,AMBER)
	_matrix(hud,"MATCH",Rect2(356,15,95,12),1.5,AMBER)
	hud.draw_line(Vector2(334,20),Vector2(334,55),Color("#765134"),1,true)
	for i in 2:
		var suffix: int = game.score % 100
		var divisor := 10 if i == 0 else 1
		var score_digit := floori(float(suffix)/divisor) % 10
		var next_digit := floori(float(game.match_number)/divisor) % 10
		var old_digit := floori(float(old)/divisor) % 10
		_digit(hud,Rect2(246+i*23,30,23,25),score_digit,Color.WHITE)
		var slot := Rect2(381+i*23,30,23,25)
		if old_digit == next_digit or progress >= 1:
			_digit(hud,slot,next_digit,Color.WHITE)
		else:
			# Move the old glyph through the top of the two-digit window. Its
			# successor moves into exactly the same slot from below.
			_digit_slice(hud,slot,old_digit,progress,1.0,0.0)
			_digit_slice(hud,slot,next_digit,0.0,progress,1.0-progress)
	if game.state == "over":
		var color := MINT if game.match_won else AMBER
		hud.draw_line(Vector2(369,58),Vector2(440,58),color,1.7,true)

static func _legend(hud: Control, label: String) -> void:
	hud.draw_rect(Rect2(290,1.5,90,10),Color("#17141a"))
	_matrix(hud,label,Rect2(290,2,90,9),1.05,AMBER)

static func _digit(hud: Control, slot: Rect2, digit: int, ink: Color) -> void:
	hud.draw_texture_rect_region(DigitStrip,slot,Rect2(digit*72,0,72,84),ink)

static func _digit_slice(hud: Control, slot: Rect2, digit: int, a: float, b: float, dest_y: float) -> void:
	if b-a < .001:
		return
	var dest := Rect2(slot.position+Vector2(0,dest_y*slot.size.y),Vector2(slot.size.x,(b-a)*slot.size.y))
	hud.draw_texture_rect_region(DigitStrip,dest,Rect2(digit*72,a*84,72,(b-a)*84))

static func _marquee(hud: Control, game, coach: String, final_score: bool) -> void:
	var left := Rect2(19,70,365,23)
	var right := Rect2(394,70,128,23)
	var whole := Rect2(19,70,502,23)
	match game.state:
		"attract","over":
			_start_lamp(hud,game)
			var message := "3 BALLS / FREE PLAY"
			if game.state == "over":
				message = "MATCH! FREE GAME" if game.match_won else "NO MATCH / GAME OVER"
				if final_score:
					message = "MATCH %02d / ENDS %02d" % [game.match_number,game.score%100]
			_matrix(hud,message,Rect2(245,70,277,23),2.15,MINT if game.match_won else AMBER)
		"match":
			_matrix(hud,"MATCH LAST TWO DIGITS FOR REPLAY",whole,2.17,AMBER)
		"ready":
			if game.auto_serving:
				_matrix(hud,"BALL SAVED / AUTO LAUNCH",whole,2.4,MINT)
			else:
				var prompt := "RELEASE TO SHOOT" if game.charging else "PULL LOWER RIGHT"
				if coach != "" and not game.charging:
					prompt = coach
				_matrix(hud,prompt,Rect2(17,70,307,23),2.0,AMBER)
				_charge_meter(hud,game)
		"live":
			var prompt: String = game.message if game.message_left > 0 else game.mission()
			if coach != "" and game.message_left <= 0:
				prompt = coach
			_matrix(hud,prompt,left,2.05,AMBER)
			hud.draw_line(Vector2(389,73),Vector2(389,90),Color("#66523c"),1,true)
			if game.ball_save_lit():
				_matrix(hud,"SAVE %02d" % ceili(game.save_left),right,2.05,MINT)
			else:
				_matrix(hud,"BONUS %dX" % game.bonus_multiplier,right,1.95,AMBER)
		"bonus":
			_matrix(hud,"BALL %d BONUS +%s" % [game.ball_number,game.format_score(game.last_bonus)],whole,2.25,AMBER)
		"tilt":
			_matrix(hud,"TILT / FLIPPERS LOCKED",whole,2.4,RUBY)

static func _start_lamp(hud: Control, game) -> void:
	var lamp := PackedVector2Array([Vector2(16,69),Vector2(226,69),Vector2(234,76),Vector2(234,87),Vector2(226,94),Vector2(16,94),Vector2(10,88),Vector2(10,75)])
	hud.draw_colored_polygon(lamp,Color("#622a24"))
	hud.draw_line(Vector2(22,69.7),Vector2(224,69.7),Color("#d6a36d"),1.1,true)
	hud.draw_line(Vector2(22,93.1),Vector2(224,93.1),Color("#a46746"),1,true)
	hud.draw_texture_rect(Coin,Rect2(21,68,31,27),false)
	_matrix(hud,"PLAY CREDIT" if game.credits > 0 else "INSERT COIN",Rect2(55,70,167,23),2.25,Color("#ffde8e"))

static func _charge_meter(hud: Control, game) -> void:
	var x := 333.0
	var w := 177.0
	var base := 84.0
	for i in 22:
		var f := (i+.5)/22.0
		var color := AMBER
		if f >= game.SKILL_MIN and f <= game.SKILL_MAX:
			color = MINT
		var lit: bool = game.charge >= f
		hud.draw_rect(Rect2(x+i*w/22.0,base-6,w/22.0-2,9),color if lit else color.darkened(.68))
	hud.draw_line(Vector2(x+w*game.SKILL_MIN,base-8),Vector2(x+w*game.SKILL_MAX,base-8),MINT,2,true)
	hud.draw_line(Vector2(x+w*game.charge,base+5),Vector2(x+w*game.charge,base+9),Color.WHITE,2,true)

static func _matrix(hud: Control, message: String, window: Rect2, dot_limit: float, color: Color) -> void:
	var line := message.strip_edges().to_upper().replace("  "," ").replace("  "," ")
	if line.is_empty():
		return
	var dot := minf(dot_limit,window.size.x / (line.length()*6.0-1.0))
	var width := (line.length()*6.0-1.0)*dot
	var pos := window.position+(window.size-Vector2(width,7.0*dot))*.5
	for i in line.length():
		var glyph := GLYPHS.find(line[i])
		if glyph > 0:
			var region := Rect2((glyph%16)*36,floori(glyph/16.0)*42,36,42)
			hud.draw_texture_rect_region(MatrixType,Rect2(pos,Vector2(6,7)*dot),region,color)
		pos.x += 6.0*dot

static func _value(hud: Control, label: String, x: float, width: float) -> void:
	hud.draw_string(Readout,Vector2(x,112.5),label,HORIZONTAL_ALIGNMENT_CENTER,width,12,Color("#f7dfb4"))

static func _mark(hud: Control, a: Vector2, b: Vector2) -> void:
	hud.draw_line(a+Vector2.DOWN,b+Vector2.DOWN,Color("#471b24"),3.1,true)
	hud.draw_line(a,b,Color("#fff2ca"),2.3,true)
