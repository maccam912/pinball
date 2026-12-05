class_name DispatchGame
extends RefCounted

signal sound(kind: String, strength: float, pan: float)
signal record_changed
signal shaker(direction: Vector2)

const Sim = preload("res://scripts/table_sim.gd")
const STEP := 1.0 / 240.0
const SKILL_MIN := 0.76
const SKILL_MAX := 0.84
const SAVE_WINDOW := 12.0
const EARNED_SAVE_WINDOW := 8.0
const MATCH_STEPS := 20
const BALLS_PER_GAME := 3

var sim := Sim.new()
var state := "attract"
var score := 0
var best := 0
var credits := 0
var ball_number := 0
var targets := 0
var spinner_ticks := 0
var bonus := 0
var last_bonus := 0
var rollover_mask := 0
var bonus_multiplier := 1
var auto_serving := false
var _save_waits_for_exit := false
var match_reveal_age := 0.0
var match_number := 0
var match_won := false
var multiball := false
var jackpots := 0
var paused := false
var charge := 0.0
var charging := false
var time := 0.0
var save_left := 0.0
var lamps := {}
var message := ""
var message_left := 0.0
var state_timer := 0.0
var rng := RandomNumberGenerator.new()
var _accumulator := 0.0
var _saved_launch := false
var _extra_eject := 0.0
var _nudges: Array[float] = []
var _match_steps_left := 0
var _match_clock := 0.0
var new_record := false
var _skill_window := 0.0

func _init() -> void:
	rng.randomize()
	sim.hit.connect(_hit)

func start_game() -> void:
	if state not in ["attract", "over"] or paused:
		return
	if credits > 0:
		credits -= 1
	else:
		sound.emit("coin", 1.0, 0.0)
	record_changed.emit()
	sound.emit("start", 0.75, 0.0)
	score = 0
	ball_number = 1
	targets = 0
	spinner_ticks = 0
	jackpots = 0
	match_won = false
	new_record = false
	_serve(false)

func flip_lane(direction: int) -> void:
	if state != "live" or paused:
		return
	if direction > 0:
		rollover_mask = ((rollover_mask << 1) | (rollover_mask >> 2)) & 7
	else:
		rollover_mask = (rollover_mask >> 1) | ((rollover_mask & 1) << 2)

func ball_save_lit() -> bool:
	return save_left > 0.0 or (state == "ready" and not _saved_launch)

func _serve(saved: bool) -> void:
	sim.clear_balls()
	sim.spawn_plunger()
	state = "ready"
	charge = 0.0
	charging = false
	_saved_launch = saved
	auto_serving = saved
	state_timer = 1.05 if saved else 0.0
	_save_waits_for_exit = false
	_extra_eject = 0.0
	multiball = false
	save_left = 0.0
	_nudges.clear()
	if not saved:
		rollover_mask = 0
		bonus_multiplier = 1
		bonus = 0
		message_left = 0.0

func pull() -> void:
	if state == "ready" and not paused and not auto_serving:
		charging = true

func release_plunger() -> void:
	if not charging:
		return
	charging = false
	if paused or state != "ready":
		return
	var power := 0.70 if charge < 0.10 else charge
	_launch_ball(power)

func _launch_ball(power: float) -> void:
	auto_serving = false
	state = "live"
	save_left = 0.0 if _saved_launch else SAVE_WINDOW
	_save_waits_for_exit = save_left > 0.0
	_skill_window = 3.0 if not _saved_launch and power >= SKILL_MIN and power <= SKILL_MAX else 0.0
	charge = 0.0
	sim.launch(power)

func nudge(direction: Vector2) -> void:
	if paused or state != "live":
		return
	while not _nudges.is_empty() and _nudges.front() < time - 4.0:
		_nudges.pop_front()
	if not _nudges.is_empty() and time - _nudges.back() < 0.20:
		return
	_nudges.append(time)
	sim.nudge(direction)
	shaker.emit(direction)
	sound.emit("nudge", 0.8, direction.x)
	if _nudges.size() == 2:
		flash("DANGER  /  EASE OFF", 1.6)
		sound.emit("tilt_warning", 0.9, 0.0)
	elif _nudges.size() >= 3:
		state = "tilt"
		state_timer = 5.0
		save_left = 0.0
		_extra_eject = 0.0
		multiball = false
		bonus = 0
		sound.emit("tilt", 1.0, 0.0)
		flash("TILT  /  FLIPPERS LOCKED", 5.0)

func flash(line: String, seconds := 1.8) -> void:
	message = line
	message_left = seconds

func advance(delta: float, left: bool, right: bool) -> void:
	if paused:
		return
	var dt := minf(delta, 0.08)
	time += dt
	message_left = maxf(0.0, message_left - dt)
	if not _save_waits_for_exit:
		save_left = maxf(0.0, save_left - dt)
	_skill_window = maxf(0.0, _skill_window - dt)
	if not lamps.is_empty():
		for key in lamps.keys():
			lamps[key] -= dt
			if lamps[key] <= 0.0:
				lamps.erase(key)
	if auto_serving:
		state_timer -= dt
		if state_timer <= 0.0:
			_launch_ball(0.72)
	if charging:
		charge = minf(1.0, charge + dt / 0.9)
	if _extra_eject > 0.0:
		_extra_eject -= dt
		if _extra_eject <= 0.0:
			sim.spawn_multiball()
			sound.emit("plunge", 0.55, -0.6)
	match state:
		"ready", "live", "tilt":
			_accumulator += dt
			while _accumulator >= STEP:
				sim.advance(STEP, left and state != "tilt", right and state != "tilt")
				_accumulator -= STEP
			if state == "live" and sim.balls.size() == 1 and sim.balls[0].state == "plunger":
				state = "ready"
				save_left = 0.0
				flash("SHORT PLUNGE  /  TRY AGAIN")
			elif state == "tilt":
				state_timer -= dt
				if state_timer <= 0.0:
					sim.clear_balls()
					_finish_ball()
		"bonus":
			state_timer -= dt
			if state_timer <= 0.0:
				if ball_number < BALLS_PER_GAME:
					ball_number += 1
					_serve(false)
				else:
					_start_match()
		"match":
			_match_clock -= dt
			if _match_clock <= 0.0:
				match_number = (match_number + 10) % 100
				_match_steps_left -= 1
				if _match_steps_left == 0:
					_finish_match()
				else:
					var travel := 1.0 - float(_match_steps_left) / MATCH_STEPS
					_match_clock += 0.065 + 0.40 * pow(travel, 3)
					sound.emit("match_tick", 0.5 + travel * 0.35, 0.0)
		"over":
			match_reveal_age += dt

func _hit(kind: String, id: int, strength: float) -> void:
	if state not in ["live", "tilt"]:
		return
	if kind == "shooter_exit":
		_save_waits_for_exit = false
		return
	var pan := -0.6 if kind in ["target", "spinner"] else (0.65 if kind in ["ramp", "rail", "plunge"] else 0.0)
	if kind in ["sling", "flipper"]:
		pan = -0.7 if id == 0 else 0.7
	if kind == "bumper":
		pan = [-0.78, 0.10, -0.30][clampi(id, 0, 2)]
	elif kind in ["buffer", "buffer_hit"]:
		pan = -0.55
	elif kind == "rollover":
		pan = [-0.60, -0.34, -0.10][clampi(id, 0, 2)]
	if kind != "spin_tick":
		sound.emit(kind, maxf(strength, 0.22), pan)
	if kind == "drain":
		if sim.balls.is_empty() and _extra_eject <= 0.0:
			if save_left > 0.0 and state == "live":
				_serve(true)
				flash("BALL SAVED", 2.8)
				sound.emit("ball_save", 1.0, 0.0)
			else:
				_finish_ball()
		elif sim.balls.size() <= 1 and _extra_eject <= 0.0 and multiball:
			multiball = false
			flash("EXPRESS COMPLETE")
		return
	if state == "tilt":
		return
	if kind in ["target", "bumper", "sling", "spinner", "ramp", "rail", "orbit", "rollover", "flipper", "buffer"]:
		lamps["%s_%d" % [kind, id]] = 0.22
	match kind:
		"buffer":
			score += 750
			bonus += 250
			flash("BUFFER STOP  +750", 1.2)
		"rollover":
			_rollover(id)
		"bumper":
			if strength > 0.78:
				shaker.emit(Vector2(pan, -0.45) * 0.18)
			score += 120
			bonus += 10
		"sling":
			score += 30
		"target":
			score += 350
			_light_target(id)
		"spin_tick":
			score += 50
			spinner_ticks += 1
			if spinner_ticks == 8:
				spinner_ticks = 0
				for i in 3:
					if not targets & (1 << i):
						_light_target(i)
						break
		"orbit":
			score += 1000
			bonus += 100
			if _skill_window > 0.0:
				score += 3000
				_skill_window = 0.0
				flash("SKILL SHOT  +3,000")
				sound.emit("whistle", 0.8, 0.0)
			else:
				flash("NIGHT LOOP  +1,000")
		"ramp":
			if multiball:
				jackpots += 1
				var award := 5000 * jackpots
				score += award
				flash("EXPRESS JACKPOT  +%s" % format_score(award), 2.5)
				sound.emit("jackpot", 1.0, 0.0)
			elif targets == 7:
				score += 2500
				targets = 0
				spinner_ticks = 0
				multiball = true
				jackpots = 0
				sim.spawn_multiball()
				_extra_eject = 0.72
				save_left = 0.0
				flash("MIDNIGHT EXPRESS  /  MULTIBALL", 3.0)
				sound.emit("multiball", 1.0, 0.0)
			else:
				score += 1200
				flash("FLYOVER  +1,200")
			bonus += 150

func _rollover(id: int) -> void:
	if id < 0 or id > 2:
		return
	if rollover_mask & (1 << id):
		score += 50
		return
	rollover_mask |= 1 << id
	score += 250
	bonus += 100
	if rollover_mask == 7:
		rollover_mask = 0
		bonus_multiplier = mini(5, bonus_multiplier + 1)
		save_left = maxf(save_left, EARNED_SAVE_WINDOW)
		lamps["rollover_bank"] = 0.85
		flash("%dX BONUS  /  SAVE LIT" % bonus_multiplier, 2.5)
		sound.emit("switch_bank", 0.9, -0.2)

func _light_target(id: int) -> void:
	if multiball or targets & (1 << id):
		return
	targets |= 1 << id
	bonus += 100
	sound.emit("lock", 0.72, -0.5)
	if targets == 7:
		flash("EXPRESS LIT  /  SHOOT THE RAMP", 3.0)
	else:
		flash("SIGNAL %d  /  CLEARED" % (id + 1))

func _finish_ball() -> void:
	state = "bonus"
	last_bonus = bonus * bonus_multiplier
	score += last_bonus
	state_timer = 1.8
	bonus = 0
	message_left = 0.0
	multiball = false

func _start_match() -> void:
	state = "match"
	_match_clock = 0.38
	_match_steps_left = MATCH_STEPS
	match_reveal_age = 0.0
	# Start the reel a known number of detents away from the random result.
	var result := rng.randi_range(0, 9) * 10
	match_number = posmod(result - 10 * MATCH_STEPS, 100)
	sound.emit("match", 0.8, 0.0)
	if score > best:
		best = score
		new_record = true
		record_changed.emit()

func _finish_match() -> void:
	state = "over"
	sound.emit("match_stop", 0.9, 0.0)
	match_won = score % 100 == match_number
	if match_won:
		credits += 1
		record_changed.emit()
		sound.emit("replay", 1.0, 0.0)

func mission() -> String:
	if multiball:
		return "SHOOT THE RAMP FOR JACKPOT"
	if targets == 7:
		return "EXPRESS LIT  /  SHOOT THE RAMP"
	var cleared := int(bool(targets & 1)) + int(bool(targets & 2)) + int(bool(targets & 4))
	return "LIGHT LEFT SIGNALS   /   %d OF 3" % cleared

static func format_score(value: int) -> String:
	var digits := str(value)
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return out
