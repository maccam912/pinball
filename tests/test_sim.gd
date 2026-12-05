extends SceneTree
## Run with godot --headless --path . --script res://tests/test_sim.gd

const Sim = preload("res://scripts/table_sim.gd")
const Layout = preload("res://scripts/table_layout.gd")
const STEP := 1.0 / 240.0
var failures := 0


func _initialize() -> void:
	_plunger()
	_cradle_and_release()
	_ramp_and_jump()
	_multiball()
	_play_complete_balls()
	if failures == 0:
		print("Pinball simulation checks passed.")
	quit(1 if failures else 0)


func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)


func _plunger() -> void:
	var sim := Sim.new()
	var ball := sim.spawn_plunger()
	sim.spawn_plunger()
	_expect(sim.balls.size() == 1, "The shooter must only serve one waiting ball.")
	sim.nudge(Vector2.LEFT)
	_expect(ball.vel == Vector2.ZERO, "A parked ball should remain in the trough during a nudge.")
	sim.launch(0.0)
	_expect(not sim.launch(0.9), "The plunger must only fire a parked ball.")
	for tick in 750:
		sim.advance(STEP, false, false)
	_expect(ball.state == "plunger" and ball.pos == Layout.PLUNGER_POS, "A weak plunge must settle for a second pull.")
	sim.launch(1.0)
	for tick in 300:
		sim.advance(STEP, false, false)
	_expect(ball.pos.x < 200 and ball.state == "free", "A full plunge should enter the left orbit.")
	_expect(ball.trail.size() == Sim.TRAIL_LENGTH, "The ball trail must remain bounded during play.")


func _cradle_and_release() -> void:
	for side in 2:
		var sim := Sim.new()
		var ball := sim.spawn_multiball()
		ball.pos = Vector2(178 if side == 0 else 333, 801)
		ball.vel = Vector2(0, 90)
		for tick in 720:
			sim.advance(STEP, side == 0, side == 1)
		var pivot := Layout.LEFT_PIVOT if side == 0 else Layout.RIGHT_PIVOT
		_expect(ball.pos.distance_to(pivot) < 27.0 and ball.vel.length() < 4.0, "A held flipper should cradle a slow feed on side %d." % side)
		for tick in 187:
			sim.advance(STEP, false, false)
		var axis_sign := 1.0 if side == 0 else -1.0
		_expect((ball.pos.x - pivot.x) * axis_sign > 40.0, "The ball must roll down the released flipper on side %d." % side)
		for tick in 14:
			sim.advance(STEP, side == 0, side == 1)
		_expect(ball.vel.y < -620.0 and ball.pos.y < 818, "The flipper must launch a moving ball up-table on side %d." % side)


func _ramp_and_jump() -> void:
	var sim := Sim.new()
	var ball := sim.spawn_multiball()
	var mouth := Layout.ramp_path()[0]
	ball.pos = mouth + Vector2(-1.0, 3.5)
	ball.vel = Vector2(180, -790)
	var states := {}
	var peak := 0.0
	for tick in 1200:
		sim.advance(STEP, false, false)
		states[ball.state] = true
		peak = maxf(peak, ball.height)
		if states.has("rail") and ball.state == "free":
			break
	_expect(states.has("ramp") and states.has("jump") and states.has("rail"), "A made ramp must enter the ramp, leave the lip, and land on the wireform.")
	_expect(peak > Layout.RAIL_HEIGHT + 3.0, "The jump must clear the elevated rail.")
	_expect(ball.state == "free" and ball.height == 0.0 and ball.pos.x > 400.0, "The rail must return the ball to the right inlane.")
	ball.pos = mouth + Vector2(-1.0, 3.5)
	ball.vel = Vector2(75.0, -220.0)
	var entered := false
	for tick in 250:
		sim.advance(STEP, false, false)
		entered = entered or ball.state == "ramp"
		if entered and ball.state == "free":
			break
	_expect(entered and ball.state == "free" and ball.pos.y >= mouth.y, "A short ramp shot should roll back out of the mouth.")


func _multiball() -> void:
	var sim := Sim.new()
	var first := sim.spawn_multiball()
	var second := sim.spawn_multiball()
	first.pos = Vector2(223, 606)
	second.pos = Vector2(250, 606)
	first.vel = Vector2(510, 0)
	second.vel = Vector2(-375, 0)
	for tick in 6:
		sim.advance(STEP, false, false)
	_expect(first.vel.x < -265 and second.vel.x > 400, "Two live balls should exchange momentum on collision.")
	var before: float = first.vel.x
	sim.nudge(Vector2.RIGHT)
	_expect(first.vel.x > before + 100, "A nudge should move a live ball.")
	first.pos = Vector2(253, 996)
	sim.advance(STEP, false, false)
	_expect(sim.balls.size() == 1 and sim.balls[0].id == second.id, "A multiball drain should retire only the drained ball.")


func _play_complete_balls() -> void:
	# The only inputs in this run are the plunger and two flipper buttons. Checking
	# all feature switches here catches isolated geometry that unit contact tests miss.
	var events := {}
	var targets := {}
	var bumpers := {}
	var flippers := {}
	for game in 36:
		var sim := Sim.new()
		var ball := sim.spawn_plunger()
		sim.hit.connect(func(kind: String, id: int, _power: float) -> void:
			events[kind] = int(events.get(kind, 0)) + 1
			if kind == "target":
				targets[id] = true
			elif kind == "bumper":
				bumpers[id] = true
			elif kind == "flipper":
				flippers[id] = true
		)
		sim.launch(0.45 + 0.55 * game / 35.0)
		var left := 0
		var right := 0
		var inner_limit := 155 + game % 10
		for tick in 240 * 75:
			if ball.pos.y >= 810 + game % 15 and ball.pos.y <= 855 + game % 15 and ball.vel.y > 0:
				if ball.pos.x > inner_limit and ball.pos.x < 245 and left == 0:
					left = 10 + game % 4
				if ball.pos.x > 266 and ball.pos.x < 511 - inner_limit and right == 0:
					right = 10 + game % 4
			sim.advance(STEP, left > 0, right > 0)
			left = maxi(left - 1, 0)
			right = maxi(right - 1, 0)
			if sim.balls.is_empty():
				break
	_expect(targets.size() == 3 and bumpers.size() == 3 and flippers.size() == 2, "Every target, bumper and flipper must be reachable from a normal plunge.")
	for kind in ["orbit", "spinner", "spin_tick", "ramp", "rail", "sling", "drain"]:
		_expect(events.has(kind), "The %s switch must be reachable in ordinary play." % kind)
	print("36 plunger-and-flipper playthroughs: ", events)
