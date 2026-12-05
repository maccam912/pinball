extends SceneTree

## A repeatable CPU timing probe. The timed interval includes two 240 Hz
## simulation steps, as required for one 120 Hz display frame with three balls.
const Simulation = preload("res://scripts/table_sim.gd")
const WARMUP := 240
const FRAMES := 7200
const STEP := 1.0 / 240.0


func _initialize() -> void:
	var sim := Simulation.new()
	sim.spawn_plunger()
	sim.launch(.95)
	var timings := PackedInt64Array()
	var total_usec := 0
	for frame in WARMUP + FRAMES:
		while sim.balls.size() < 3:
			sim.spawn_multiball()
		if frame % 45 == 0:
			sim.launch(.85)
		var left := frame % 74 < 11
		var right := frame % 69 < 13
		var start := Time.get_ticks_usec()
		sim.advance(STEP, left, right)
		sim.advance(STEP, left, right)
		var elapsed := Time.get_ticks_usec() - start
		if frame >= WARMUP:
			timings.append(elapsed)
			total_usec += elapsed
	timings.sort()
	print("Three-ball simulation, %d frames at two 240 Hz steps/frame: mean %.3f ms, p95 %.3f ms, p99 %.3f ms. CPU simulation only." % [
		FRAMES, total_usec / (FRAMES * 1000.), timings[int(FRAMES * .95)] / 1000., timings[int(FRAMES * .99)] / 1000.
	])
	quit()
