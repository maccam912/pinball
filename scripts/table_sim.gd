class_name TableSim
extends RefCounted
## A fixed-step rolling-ball solver. Floor contacts are circular in the table plane.
## The ramp, ballistic jump and raised wireform each track an independent elevation.

signal hit(kind: String, id: int, strength: float)

const Layout = preload("res://scripts/table_layout.gd")
const RADIUS := Layout.BALL_RADIUS
const GRAVITY := 485.0
const DRAG := 0.055
const REST_ANGLE := deg_to_rad(22.0)
const HELD_ANGLE := deg_to_rad(-30.0)
const BAT_RISE := 0.047
const BAT_FALL := 0.071
const BAT_BASE := 10.0
const BAT_TIP := 6.5
const CELL_SIZE := 96.0
const TRAIL_INTERVAL := 1.0 / 72.0
const TRAIL_LENGTH := 16

var balls: Array = []
var time := 0.0
var buffer_offset := 0.0
var buffer_velocity := 0.0
var spinner_angle := 0.0
var spinner_speed := 0.0
var _spin_travel := 0.0
var _next_id := 1
var _bats: Array = []
var _angle := PackedFloat64Array([REST_ANGLE, REST_ANGLE])
var _bat_speed := PackedFloat64Array([0.0, 0.0])
var _cells: Dictionary = {}
var _rollovers := Layout.rollovers()
var _buffer := Layout.buffer()
var _buffer_armed := true
var _ramp := Layout.ramp_path()
var _rail := Layout.rail_path()
var _ramp_lengths := PackedFloat32Array()
var _rail_lengths := PackedFloat32Array()
var _events: Array = []


func _init() -> void:
	for segment in Layout.walls():
		_register(segment)
	for target in Layout.targets():
		_register({"a": target.a, "b": target.b, "kind": "target", "id": target.id, "r": 3.0})
	var bumpers := Layout.bumpers()
	for index in bumpers.size():
		var cap: Dictionary = bumpers[index]
		_register({"a": cap.pos, "b": cap.pos, "kind": "bumper", "id": index, "r": cap.r})
	_ramp_lengths = _distances(_ramp)
	_rail_lengths = _distances(_rail)
	for side in 2:
		var pivot := Layout.LEFT_PIVOT if side == 0 else Layout.RIGHT_PIVOT
		_bats.append({"a": pivot, "b": pivot, "r": BAT_BASE, "tip_r": BAT_TIP})
	_update_bats(0.0, false, false)


func spawn_plunger() -> Dictionary:
	for ball in balls:
		if ball.state == "plunger":
			return ball
	var ball := _new_ball(Layout.PLUNGER_POS, Vector2.ZERO, "plunger")
	balls.append(ball)
	return ball


func launch(power: float) -> bool:
	for ball in balls:
		if ball.state != "plunger":
			continue
		var charge := clampf(power, 0.0, 1.0)
		ball.state = "free"
		ball.vel = Vector2(0, -lerpf(540.0, 1540.0, charge))
		ball.orbit_entry = 1
		ball.leaving_shooter = true
		hit.emit("plunge", 0, charge)
		return true
	return false


func spawn_multiball() -> Dictionary:
	var angle := deg_to_rad(-21.0 + (_next_id % 4) * 5.0)
	var ball := _new_ball(Layout.MULTIBALL_EJECT, Vector2.RIGHT.rotated(angle) * 570.0, "free")
	balls.append(ball)
	return ball


func clear_balls() -> void:
	balls.clear()
	buffer_offset = 0.0
	buffer_velocity = 0.0
	_buffer_armed = true


func nudge(direction: Vector2) -> void:
	var impulse := direction.limit_length(1.0) * 170.0
	for ball in balls:
		if ball.state == "free":
			ball.vel += impulse


func flipper_segments() -> Array:
	return _bats


func advance(dt: float, left: bool, right: bool) -> void:
	if dt <= 0.0:
		return
	# The caller normally supplies 1/240 s. Keep collisions resolved at this cadence
	# for tools and callers that submit a larger elapsed slice.
	var pieces := maxi(1, ceili(dt * 240.0 - 0.000001))
	var step := dt / pieces
	for piece in pieces:
		time += step
		_update_buffer(step)
		_update_bats(step, left, right)
		spinner_angle = fposmod(spinner_angle + spinner_speed * step, TAU)
		_spin_travel += absf(spinner_speed) * step
		if _spin_travel >= TAU:
			_spin_travel -= TAU
			_events.append(["spin_tick", 0, minf(absf(spinner_speed) / 100.0, 1.0)])
		spinner_speed = move_toward(spinner_speed, 0.0, 24.0 * step)
		for index in range(balls.size() - 1, -1, -1):
			var ball: Dictionary = balls[index]
			match ball.state:
				"free":
					_move_on_floor(ball, step)
				"ramp", "jump", "rail":
					_move_on_track(ball, step)
			if ball.pos.y > 994.0 and ball.state == "free":
				balls.remove_at(index)
				_events.append(["drain", ball.id, 1.0])
			elif ball.state != "plunger":
				_record_trail(ball, step)
		if balls.size() > 1:
			_collide_balls()
	if not _events.is_empty():
		var events := _events
		_events = []
		for event in events:
			hit.emit(event[0], event[1], event[2])


func _new_ball(pos: Vector2, vel: Vector2, state: String) -> Dictionary:
	var ball := {
		"id": _next_id, "pos": pos, "vel": vel, "state": state,
		"leaving_shooter": false, "height": 0.0, "trail": [], "trail_clock": 0.0, "spin": 0.0,
		"switch_times": {}, "orbit_entry": -1, "orbit_top": false,
		"distance": 0.0, "track_speed": 0.0, "ramp_offset": 0.0,
		"jump_t": 0.0, "jump_duration": 0.0
	}
	_next_id += 1
	return ball


func _update_bats(dt: float, left: bool, right: bool) -> void:
	for side in 2:
		var pressed := left if side == 0 else right
		var old_angle := _angle[side]
		var target := HELD_ANGLE if pressed else REST_ANGLE
		var travel := absf(HELD_ANGLE - REST_ANGLE) / (BAT_RISE if pressed else BAT_FALL)
		_angle[side] = move_toward(old_angle, target, travel * dt)
		var handedness := 1.0 if side == 0 else -1.0
		_bat_speed[side] = (_angle[side] - old_angle) * handedness / dt if dt > 0.0 else 0.0
		var bat: Dictionary = _bats[side]
		bat.b = bat.a + Vector2(cos(_angle[side]) * handedness, sin(_angle[side])) * Layout.FLIPPER_LENGTH


func _move_on_floor(ball: Dictionary, dt: float) -> void:
	var old: Vector2 = ball.pos
	var vel: Vector2 = ball.vel
	vel.y += GRAVITY * dt
	ball.spin *= 1.0 - 0.48 * dt
	ball.vel = (vel * (1.0 - DRAG * dt)).limit_length(1840.0)
	ball.pos += ball.vel * dt
	var segments: Array = _cells.get(_cell(ball.pos), [])
	for segment in segments:
		_floor_contact(ball, segment)
	# Only balls near the cage need the moving steel-on-steel contact.
	if absf(ball.pos.x - _buffer.home.x) < 76.0 and absf(ball.pos.y - _buffer.home.y) < 84.0:
		_buffer_contact(ball)
	for side in 2:
		if absf(ball.pos.y - Layout.LEFT_PIVOT.y) < 80.0:
			_bat_contact(ball, side)
	if ball.pos.x > 515.0 and ball.pos.y >= Layout.PLUNGER_POS.y and ball.vel.y >= 0.0:
		ball.pos = Layout.PLUNGER_POS
		ball.vel = Vector2.ZERO
		ball.state = "plunger"
		ball.leaving_shooter = false
		ball.trail.clear()
		return
	_switches(ball, old)


func _update_buffer(dt: float) -> void:
	if buffer_offset == 0.0 and buffer_velocity == 0.0:
		return
	# The captive ball rides uphill into the switch. Its return spring and
	# rolling losses bring it gently back to the keeper pins between shots.
	var acceleration: float = GRAVITY * _buffer.axis.y - 9.0 * buffer_offset - 2.4 * buffer_velocity
	buffer_velocity += acceleration * dt
	buffer_offset += buffer_velocity * dt
	if buffer_offset >= _buffer.travel:
		if _buffer_armed:
			_events.append(["buffer", 0, clampf(buffer_velocity / 750.0, 0.42, 1.0)])
			_buffer_armed = false
		buffer_offset = _buffer.travel
		buffer_velocity *= -0.22
	elif buffer_offset <= 0.0:
		buffer_offset = 0.0
		buffer_velocity = 0.0
	if buffer_offset < _buffer.travel * 0.50:
		_buffer_armed = true


func _buffer_contact(ball: Dictionary) -> void:
	var center: Vector2 = _buffer.home + _buffer.axis * buffer_offset
	var gap: Vector2 = ball.pos - center
	var diameter: float = RADIUS + _buffer.r
	var squared := gap.length_squared()
	if squared >= diameter * diameter:
		return
	var normal := gap.normalized() if squared > 0.000001 else -Vector2(_buffer.axis)
	ball.pos += normal * (diameter - sqrt(squared) + 0.005)
	var relative: Vector2 = ball.vel - _buffer.axis * buffer_velocity
	var closing := -relative.dot(normal)
	if closing <= 0.0:
		return
	# Equal steel masses exchange momentum along the impact normal. The guide
	# reacts the sideways component of the captive ball's impulse.
	var projection: float = normal.dot(_buffer.axis)
	var impulse := closing * 1.79 / (1.0 + projection * projection)
	ball.vel += normal * impulse
	buffer_velocity -= impulse * projection
	if closing > 80.0 and _switch_ready(ball, 90, 0.12):
		_events.append(["buffer_hit", 0, clampf(closing / 850.0, 0.18, 1.0)])


func _floor_contact(ball: Dictionary, segment: Dictionary) -> void:
	var pos: Vector2 = ball.pos
	var delta: Vector2 = segment.ab
	var fraction := clampf((pos - segment.a).dot(delta) * segment.inv_len_sq, 0.0, 1.0)
	var gap := pos - (Vector2(segment.a) + delta * fraction)
	# The wire gate swings toward the orbit on an upward plunge and closes
	# against returning balls, feeding them to the right side of the field.
	if segment.kind == "gate" and (ball.vel.y < 0.0 or gap.y > 0.0):
		return
	var radius: float = RADIUS + segment.r
	var squared := gap.length_squared()
	if squared >= radius * radius:
		return
	var normal: Vector2 = gap.normalized() if squared > 0.000001 else -Vector2(ball.vel).normalized()
	if normal == Vector2.ZERO:
		normal = Vector2.UP
	ball.pos += normal * (radius - sqrt(squared) + 0.005)
	var vel: Vector2 = ball.vel
	var incoming := -vel.dot(normal)
	if incoming <= 0.0:
		return
	var restitution := 0.58 if incoming > 45.0 else 0.0
	var impulse := incoming * (1.0 + restitution)
	match segment.kind:
		"bumper":
			if _switch_ready(ball, 10 + int(segment.id), 0.065):
				impulse = incoming + clampf(incoming * 0.74 + 430.0, 755.0, 1250.0)
				_events.append(["bumper", segment.id, clampf(impulse / 1240.0, 0.3, 1.0)])
		"sling":
			if incoming > 27.0 and _switch_ready(ball, 20 + int(segment.id), 0.11):
				impulse = incoming + maxf(320.0, incoming * 0.66 + 160.0)
				_events.append(["sling", segment.id, clampf(impulse / 700.0, 0.35, 1.0)])
		"target":
			if incoming > 35.0 and _switch_ready(ball, 30 + int(segment.id), 0.12):
				_events.append(["target", segment.id, clampf(incoming / 900.0, 0.25, 1.0)])
		_:
			if incoming > 180.0 and _switch_ready(ball, 40, 0.095):
				_events.append(["wall", 0, clampf(incoming / 1000.0, 0.12, 1.0)])
	ball.vel = vel + normal * impulse
	var friction := 0.12 if segment.kind in ["sling", "bumper", "target"] else 0.045
	_contact_friction(ball, normal, vel, impulse, friction)


func _bat_contact(ball: Dictionary, side: int) -> void:
	var bat: Dictionary = _bats[side]
	var axis: Vector2 = bat.b - bat.a
	var fraction := clampf((Vector2(ball.pos) - bat.a).dot(axis) / axis.length_squared(), 0.0, 1.0)
	var arm := axis * fraction
	var gap: Vector2 = ball.pos - (bat.a + arm)
	var radius := RADIUS + lerpf(BAT_BASE, BAT_TIP, fraction)
	var distance := gap.length()
	if distance >= radius:
		return
	var normal := gap / distance if distance > 0.0001 else Vector2.UP
	ball.pos += normal * (radius - distance + 0.005)
	var surface := Vector2(-arm.y, arm.x) * _bat_speed[side]
	var relative: Vector2 = ball.vel - surface
	var incoming := -relative.dot(normal)
	if incoming <= 0.0:
		return
	var restitution := 0.36 if incoming > 55.0 else 0.0
	var impulse := incoming * (1.0 + restitution)
	ball.vel += normal * impulse
	_contact_friction(ball, normal, relative, impulse, 0.15)
	if incoming > 145.0 and _switch_ready(ball, 50 + side, 0.07):
		_events.append(["flipper", side, clampf(incoming / 1200.0, 0.1, 1.0)])


func _contact_friction(ball: Dictionary, normal: Vector2, relative: Vector2, impulse: float, coefficient: float) -> void:
	# spin is rim speed about the table normal. A solid sphere has I = 2mr²/5,
	# so stopping slip takes 2/7 of its speed as tangential linear impulse.
	var tangent := Vector2(-normal.y, normal.x)
	var slip: float = relative.dot(tangent) - ball.spin
	var friction := clampf(-slip * (2.0 / 7.0), -coefficient * impulse, coefficient * impulse)
	ball.vel += tangent * friction
	ball.spin -= 2.5 * friction


func _switches(ball: Dictionary, old: Vector2) -> void:
	var pos: Vector2 = ball.pos
	var vel: Vector2 = ball.vel
	if ball.leaving_shooter and pos.x > Layout.SHOOTER_GATE_A.x:
		var gate := Layout.SHOOTER_GATE_B - Layout.SHOOTER_GATE_A
		if gate.cross(old - Layout.SHOOTER_GATE_A) > 0.0 and gate.cross(pos - Layout.SHOOTER_GATE_A) <= 0.0:
			ball.leaving_shooter = false
			_events.append(["shooter_exit", 0, 1.0])
	# A floor switch closes as the ball center passes the wire in either
	# direction. Interpolate the crossing so diagonal shots near an edge count.
	var switch_y: float = _rollovers[0].pos.y
	if (old.y < switch_y and pos.y >= switch_y) or (old.y > switch_y and pos.y <= switch_y):
		var x := lerpf(old.x, pos.x, inverse_lerp(old.y, pos.y, switch_y))
		for lane in _rollovers:
			if x >= lane.a.x and x <= lane.b.x and _switch_ready(ball, 80 + int(lane.id), 0.16):
				_events.append(["rollover", lane.id, clampf(absf(vel.y) / 650.0, 0.28, 1.0)])
	if (old.y - 367.0) * (pos.y - 367.0) <= 0.0 and absf(vel.y) > 25.0:
		if pos.x >= 24.0 and pos.x <= 84.0 and _switch_ready(ball, 60, 0.10):
			spinner_speed = signf(vel.y) * clampf(absf(vel.y) * 0.057, 8.0, 56.0)
			_events.append(["spinner", 0, clampf(absf(vel.y) / 1000.0, 0.2, 1.0)])
	if old.y >= 283.0 and pos.y < 283.0 and (pos.x < 67.0 or pos.x > 451.0):
		ball.orbit_entry = 0 if pos.x < 67.0 else 1
		ball.orbit_top = false
	if pos.y <= 111.0 and pos.x > 170.0 and pos.x < 401.0 and ball.orbit_entry != -1:
		ball.orbit_top = true
	if old.y < 285.0 and pos.y >= 285.0:
		var exit_side := 0 if pos.x < 70.0 else (1 if pos.x > 451.0 else -1)
		if ball.orbit_top and exit_side != -1 and exit_side != ball.orbit_entry:
			_events.append(["orbit", exit_side, clampf(vel.length() / 1000.0, 0.3, 1.0)])
		ball.orbit_entry = -1
		ball.orbit_top = false
	if old.y >= _ramp[0].y and pos.y < _ramp[0].y and absf(pos.x - _ramp[0].x) <= 18.0 and vel.y < -70.0:
		var tangent := (_ramp[1] - _ramp[0]).normalized()
		ball.track_speed = vel.dot(tangent)
		if ball.track_speed > 55.0:
			ball.state = "ramp"
			ball.distance = 0.0
			ball.ramp_offset = pos.x - _ramp[0].x
			ball.pos = Vector2(pos.x, _ramp[0].y)


func _move_on_track(ball: Dictionary, dt: float) -> void:
	match ball.state:
		"ramp":
			# Combined downhill gravity and the work of lifting a steel ball to the lip.
			ball.track_speed -= 735.0 * dt
			ball.distance += ball.track_speed * dt
			var ramp_length := _ramp_lengths[-1]
			if ball.distance < 0.0:
				ball.state = "free"
				ball.height = 0.0
				ball.pos = _ramp[0] + Vector2(ball.ramp_offset, 2.0)
				ball.vel = (_ramp[1] - _ramp[0]).normalized() * ball.track_speed
			elif ball.distance >= ramp_length:
				ball.state = "jump"
				ball.jump_t = 0.0
				ball.jump_duration = _ramp[-1].distance_to(_rail[0]) / maxf(280.0, ball.track_speed)
				ball.pos = _ramp[-1]
				ball.height = Layout.RAIL_HEIGHT
				_events.append(["ramp", 0, clampf(ball.track_speed / 900.0, 0.3, 1.0)])
			else:
				ball.pos = _path_sample(_ramp, _ramp_lengths, ball.distance)
				ball.pos.x += ball.ramp_offset * (1.0 - smoothstep(0.0, 70.0, ball.distance))
				ball.height = Layout.RAIL_HEIGHT * ball.distance / ramp_length
		"jump":
			ball.jump_t += dt
			var t := clampf(ball.jump_t / ball.jump_duration, 0.0, 1.0)
			ball.pos = _ramp[-1].lerp(_rail[0], t)
			# The upturned lip launches off the ramp. Constant vertical gravity brings
			# the ball back to the height of the wireform at the catch point.
			ball.height = Layout.RAIL_HEIGHT + 0.5 * 6800.0 * ball.jump_duration * ball.jump_duration * t * (1.0 - t)
			if t >= 1.0:
				ball.state = "rail"
				ball.distance = 0.0
				ball.track_speed = clampf(ball.track_speed * 0.81, 465.0, 860.0)
				_events.append(["rail", 0, clampf(ball.track_speed / 850.0, 0.3, 1.0)])
		"rail":
			var old: Vector2 = ball.pos
			ball.distance += ball.track_speed * dt
			ball.pos = _path_sample(_rail, _rail_lengths, ball.distance)
			ball.vel = (ball.pos - old) / dt
			# Rolling losses in the curved wireform bleed off plunge speed. Preserve
			# the remaining speed at the exit so strong and weak shots feed differently.
			var acceleration := GRAVITY * Vector2(ball.vel).normalized().y - 0.72 * float(ball.track_speed)
			ball.track_speed = clampf(ball.track_speed + acceleration * dt, 160.0, 1150.0)
			ball.height = Layout.rail_elevation(ball.distance / _rail_lengths[-1])
			if ball.distance >= _rail_lengths[-1]:
				ball.state = "free"
				ball.height = 0.0
				ball.vel = (_rail[-1] - _rail[-2]).normalized() * ball.track_speed


func _collide_balls() -> void:
	for first in range(balls.size() - 1):
		var a: Dictionary = balls[first]
		if a.state != "free":
			continue
		for second in range(first + 1, balls.size()):
			var b: Dictionary = balls[second]
			if b.state != "free":
				continue
			var gap: Vector2 = b.pos - a.pos
			var distance := gap.length()
			if distance >= 2.0 * RADIUS:
				continue
			var normal := gap / distance if distance > 0.0001 else Vector2.RIGHT
			var correction := normal * (RADIUS - 0.5 * distance + 0.005)
			a.pos -= correction
			b.pos += correction
			var closing: float = (Vector2(a.vel) - b.vel).dot(normal)
			if closing > 0.0:
				var impulse := normal * closing * 0.93
				a.vel -= impulse
				b.vel += impulse
				if closing > 110.0 and _switch_ready(a, 70, 0.08):
					_events.append(["wall", 0, minf(closing / 850.0, 1.0)])


func _record_trail(ball: Dictionary, dt: float) -> void:
	ball.trail_clock += dt
	if ball.trail_clock >= TRAIL_INTERVAL:
		ball.trail_clock -= TRAIL_INTERVAL
		ball.trail.append(ball.pos)
		if ball.trail.size() > TRAIL_LENGTH:
			ball.trail.pop_front()


func _switch_ready(ball: Dictionary, key: int, cooldown: float) -> bool:
	if time < float(ball.switch_times.get(key, -1.0)):
		return false
	ball.switch_times[key] = time + cooldown
	return true


func _register(segment: Dictionary) -> void:
	var a: Vector2 = segment.a
	var b: Vector2 = segment.b
	var delta := b - a
	segment.ab = delta
	segment.inv_len_sq = 1.0 / delta.length_squared() if delta != Vector2.ZERO else 0.0
	var padding := Vector2.ONE * (float(segment.r) + RADIUS + 1.0)
	var first := _cell(a.min(b) - padding)
	var last := _cell(a.max(b) + padding)
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var key := Vector2i(x, y)
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append(segment)


func _cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.y / CELL_SIZE))


func _distances(path: PackedVector2Array) -> PackedFloat32Array:
	var distances := PackedFloat32Array([0.0])
	for index in range(1, path.size()):
		distances.append(distances[-1] + path[index - 1].distance_to(path[index]))
	return distances


func _path_sample(path: PackedVector2Array, lengths: PackedFloat32Array, distance: float) -> Vector2:
	var index := clampi(lengths.bsearch(distance), 1, path.size() - 1)
	var fraction := inverse_lerp(lengths[index - 1], lengths[index], distance)
	return path[index - 1].lerp(path[index], clampf(fraction, 0.0, 1.0))
