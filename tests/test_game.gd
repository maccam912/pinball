extends SceneTree
## Run with godot --headless --path . --script res://tests/test_game.gd

const Game = preload("res://scripts/game.gd")
const FRAME := 1.0 / 120.0
var failures := 0


func _initialize() -> void:
	_scoring_and_multiball()
	_plunger_skill()
	_saved_ball()
	_rollover_awards()
	_tilt()
	_play_three_balls(true)
	_play_three_balls(false)
	if failures == 0:
		print("Pinball cabinet scoring, multiball, tilt, bonus, match and credit checks passed.")
	quit(1 if failures else 0)


func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)


func _sounds(game: Game) -> Dictionary:
	var count := {}
	game.sound.connect(func(kind: String, _power: float, _pan: float) -> void:
		count[kind] = int(count.get(kind, 0)) + 1
	)
	return count


func _advance(game: Game, frames: int, left := false, right := false) -> void:
	for frame in frames:
		game.advance(FRAME, left, right)


func _launch(game: Game, charge := 0.8) -> void:
	game.pull()
	for frame in 112:
		if game.charge >= charge:
			break
		game.advance(FRAME, false, false)
	game.release_plunger()
	_expect(game.state == "live", "Releasing a charged plunger should start live play.")


func _drain_one(game: Game) -> void:
	# Place one live ball at the actual trough. The following physics tick removes
	# it and notifies the cabinet through the same switch as an ordinary drain.
	var ball: Dictionary = game.sim.balls[0]
	ball.state = "free"
	ball.pos = Vector2(255, 996)
	ball.vel = Vector2(0, 500)
	game.advance(FRAME, false, false)


func _scoring_and_multiball() -> void:
	var game := Game.new()
	var sounds := _sounds(game)
	game.start_game()
	_launch(game)
	# Isolate the cabinet award schedule by sending switches over the simulation
	# signal. The physical reachability of these switches is covered in test_sim.
	game.sim.hit.emit("bumper", 1, 1.0)
	game.sim.hit.emit("sling", 0, 1.0)
	_expect(game.score == 150 and game.bonus == 10, "Bumper and sling should award their points and bumper bonus.")
	game.sim.hit.emit("target", 2, 1.0)
	game.sim.hit.emit("target", 2, 1.0)
	_expect(game.score == 850 and game.targets == 4 and game.bonus == 110, "A repeat target should score but only light its signal once.")
	for revolution in 7:
		game.sim.hit.emit("spin_tick", 0, 1.0)
	_expect(game.targets == 4 and game.spinner_ticks == 7, "A partial spinner award should retain its revolution count.")
	game.sim.hit.emit("spin_tick", 0, 1.0)
	_expect(game.score == 1250 and game.targets == 5 and game.spinner_ticks == 0, "Eight revolutions should light the first unlit signal.")
	game.sim.hit.emit("target", 1, 1.0)
	_expect(game.targets == 7 and not game.multiball, "Clearing all signals should light the multiball ramp.")
	game.sim.hit.emit("ramp", 0, 1.0)
	_expect(game.multiball and game.sim.balls.size() == 2 and game.targets == 0, "The lit ramp should award multiball and eject its first ball.")
	_expect(game.score == 4100 and game.bonus == 460 and sounds.get("multiball") == 1, "Starting multiball should award the start points and bonus once.")
	_advance(game, 90)
	_expect(game.sim.balls.size() == 3, "The second eject should follow on a delay.")
	var old_score := game.score
	game.sim.hit.emit("ramp", 0, 1.0)
	game.sim.hit.emit("ramp", 0, 1.0)
	_expect(game.jackpots == 2 and game.score == old_score + 15000 and sounds.get("jackpot") == 2, "Consecutive ramp jackpots should award 5,000 then 10,000.")
	_drain_one(game)
	_expect(game.sim.balls.size() == 2 and game.multiball and game.state == "live", "A first multiball drain should keep the mode and ball alive.")
	_drain_one(game)
	_expect(game.sim.balls.size() == 1 and not game.multiball and game.state == "live" and game.ball_number == 1, "Returning to one ball should end multiball and preserve the player's turn.")
	var final_bonus := game.bonus
	var before_bonus := game.score
	_drain_one(game)
	_expect(game.state == "bonus" and game.score == before_bonus + final_bonus and game.last_bonus == final_bonus, "The final drain should pay the earned bonus exactly once.")


func _saved_ball() -> void:
	var game := Game.new()
	var sounds := _sounds(game)
	game.start_game()
	_expect(game.ball_save_lit(), "A fresh serve should light the save insert.")
	_launch(game, 0.18)
	_advance(game, 420)
	_expect(game.state == "ready" and game.ball_number == 1 and not sounds.has("ball_save"), "A short plunge should allow another pull without using the ball save.")
	_launch(game)
	_advance(game, 24)
	_expect(is_equal_approx(game.save_left, Game.SAVE_WINDOW), "Time in the shooter lane must not consume ball save.")
	for frame in 220:
		if sounds.has("orbit") or game.save_left < Game.SAVE_WINDOW - 0.25:
			break
		game.advance(FRAME, false, false)
	_expect(game.save_left < Game.SAVE_WINDOW and game.save_left > 11.0, "A real gate exit must start the save countdown.")
	game.sim.hit.emit("bumper", 0, 1.0)
	var earned := game.bonus
	_drain_one(game)
	_expect(game.state == "ready" and game.auto_serving and game.ball_number == 1 and game.bonus == earned and sounds.get("ball_save") == 1, "An early drain should preserve the ball and schedule an automatic serve.")
	game.pull()
	_expect(not game.charging, "The automatic shooter should own the saved ball until it fires.")
	game.paused = true
	_advance(game, 150)
	_expect(game.auto_serving, "Pausing must hold the saved ball in the shooter.")
	game.paused = false
	_advance(game, 130)
	_expect(game.state == "live" and not game.ball_save_lit(), "Saved ball must relaunch without spending a numbered ball or granting a fresh save.")
	_drain_one(game)
	_expect(game.state == "bonus" and game.last_bonus == earned and sounds.get("ball_save") == 1, "The next drain should pay the bonus.")
	_advance(game, 220)
	_expect(game.state == "ready" and game.ball_number == 2 and game.bonus == 0, "The next numbered ball should start with a fresh bonus.")


func _rollover_awards() -> void:
	var game := Game.new()
	game.start_game()
	_launch(game)
	game.sim.hit.emit("shooter_exit", 0, 1.)
	game.save_left = 0.
	game.sim.hit.emit("rollover", 0, .5)
	game.sim.hit.emit("rollover", 0, .5)
	_expect(game.score == 300 and game.rollover_mask == 1 and game.bonus == 100, "A repeated wire scores without advancing the bank twice.")
	game.flip_lane(-1)
	_expect(game.rollover_mask == 4, "Left lane change wraps the left light back to the right.")
	game.flip_lane(1)
	_expect(game.rollover_mask == 1, "Right lane change wraps the right light back to the left.")
	for bank in 5:
		for id in range(1 if bank == 0 else 0, 3):
			game.sim.hit.emit("rollover", id, 0.65)
		_expect(game.rollover_mask == 0 and game.bonus_multiplier == mini(bank + 2, 5), "Each completed bank should relight the wires and increase the bonus multiplier up to five.")
	_expect(game.save_left == Game.EARNED_SAVE_WINDOW and game.lamps.has("rollover_bank"), "Clearing the bank should light ball save and all three celebration lamps.")
	var before_buffer := game.bonus
	game.sim.hit.emit("buffer", 0, 0.85)
	_expect(game.bonus == before_buffer + 250 and game.lamps.has("buffer_0"), "A full buffer stroke should light the stop and bank a multiplied bonus.")
	var earned := game.bonus
	_drain_one(game)
	_expect(game.auto_serving and game.bonus_multiplier == 5 and game.bonus == earned, "A rollover save must preserve multiplier and bonus.")
	_advance(game, 130)
	var score_before := game.score
	_drain_one(game)
	_expect(game.score == score_before + earned * 5, "The displayed bonus multiplier must be applied to the drain award once.")
	_advance(game, 220)
	_expect(game.bonus_multiplier == 1 and game.rollover_mask == 0, "The next numbered ball should reset the rollover bank.")


func _plunger_skill() -> void:
	for intended_charge in [0.0, 0.80, 0.95]:
		var game := Game.new()
		var sounds := _sounds(game)
		game.start_game()
		_launch(game, intended_charge)
		if intended_charge == 0.0:
			var reference_sim := Game.Sim.new()
			var reference_ball := reference_sim.spawn_plunger()
			reference_sim.launch(0.70)
			_expect(is_equal_approx(game.sim.balls[0].vel.y, reference_ball.vel.y), "A tap should use the standard 70% plunger impulse.")
		_advance(game, 310)
		_expect(sounds.has("orbit"), "The test plunge should reach the outside loop.")
		_expect(sounds.has("whistle") == (intended_charge == 0.80), "Only a marked-strength plunge should earn the orbit skill shot.")


func _tilt() -> void:
	var game := Game.new()
	var sounds := _sounds(game)
	game.start_game()
	_launch(game)
	game.sim.hit.emit("bumper", 0, 1.0)
	game.nudge(Vector2.LEFT)
	game.nudge(Vector2.RIGHT)
	_expect(sounds.get("nudge") == 1 and not sounds.has("tilt_warning"), "Duplicate touches within the debounce period must count as one nudge.")
	_advance(game, 27)
	game.nudge(Vector2.RIGHT)
	_expect(game.state == "live" and sounds.get("tilt_warning") == 1, "Two deliberate nudges should warn while keeping play live.")
	_advance(game, 27)
	game.nudge(Vector2.LEFT)
	_expect(game.state == "tilt" and game.save_left == 0.0 and game.bonus == 0 and sounds.get("tilt") == 1, "A third nudge should tilt the machine, forfeit bonus and cancel the save.")
	var at_tilt := game.score
	game.sim.hit.emit("target", 0, 1.0)
	_advance(game, 20, true, true)
	for flipper in game.sim.flipper_segments():
		_expect(flipper.b.y > flipper.a.y, "A tilted machine must leave both flippers down.")
	_drain_one(game)
	_expect(game.state == "bonus" and game.score == at_tilt and game.last_bonus == 0, "A tilted ball should drain without further scoring.")


func _play_three_balls(want_match: bool) -> void:
	var game := Game.new()
	var sounds := _sounds(game)
	game.start_game()
	var started := {}
	var saw_match := false
	# Without flipping, all three balls eventually drain. Use regular plunger input
	# for each serve, including the relaunch following an early drain.
	for frame in 120 * 240:
		if game.state == "ready" and not game.auto_serving:
			started[game.ball_number] = true
			_launch(game, 0.81 - 0.065 * game.ball_number)
		if game.state == "bonus" and game.ball_number == 3 and not saw_match:
			game.rng.seed = _match_seed_for(game.score, want_match)
			saw_match = true
		if game.state == "over":
			break
		game.advance(FRAME, false, false)
	_expect(game.state == "over" and saw_match and started.size() == 3, "A regular game must play three balls and reach the end-of-game match.")
	_expect(game.score > 0 and game.best == game.score and sounds.get("match") == 1, "A completed game should store the high score and draw one match.")
	_expect(sounds.get("match_tick") == Game.MATCH_STEPS - 1 and sounds.get("match_stop") == 1, "The match reel must spin and land exactly once.")
	_expect(game.match_won == want_match and (game.match_number == game.score % 100) == want_match, "The actual final two digits must determine replay.")
	_expect(game.credits == int(want_match) and int(sounds.get("replay", 0)) == int(want_match), "A match should award one replay credit and sound the knocker once.")
	var high_score := game.best
	game.start_game()
	_expect(game.state == "ready" and game.credits == 0 and game.best == high_score and game.score == 0, "Either a replay credit or an unlimited quarter should start a fresh game.")
	_expect(sounds.get("coin") == (1 if want_match else 2), "A replay credit should be consumed before taking a fresh quarter.")


func _match_seed_for(score: int, win: bool) -> int:
	var probe := RandomNumberGenerator.new()
	for seed_value in 1024:
		probe.seed = seed_value
		if (probe.randi_range(0, 9) * 10 == score % 100) == win:
			return seed_value
	_expect(false, "A deterministic match draw could not be chosen.")
	return 0
