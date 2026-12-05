class_name TableLayout
extends RefCounted
## Dimensions are table units, with +Y toward the player. Elevation is measured from the wood.
## Curved guides are drawn through their control points as centripetal splines. The
## simulation and the cabinet renderer read the same resampled paths, so every
## rail, rubber and wall face sits exactly where the ball meets it.

const BALL_RADIUS := 9.5
const PLUNGER_POS := Vector2(528, 911)
const RAIL_HEIGHT := 44.0
const SHOOTER_GATE_A := Vector2(506, 160)
const SHOOTER_GATE_B := Vector2(539, 128)
const LEFT_PIVOT := Vector2(151, 844)
const RIGHT_PIVOT := Vector2(360, 844)
const FLIPPER_LENGTH := 86.0
const MULTIBALL_EJECT := Vector2(87, 476)
const SLING_LEFT := [Vector2(87, 683), Vector2(91, 736), Vector2(144, 770)]
const SPLINE_SPACING := 6.0
const SPLINE_TOLERANCE := 0.03

static var _guide_cache: Array = []


## Every fixed guide, wall and rubber run as a dictionary:
## points (the contact polyline), visual (the drawn curve, usually the same
## samples), r (contact radius), kind (contact behavior), id, style (how the
## cabinet builds it) and face (+1/-1 side the ball plays on, 0 for both).
static func guides() -> Array:
	if not _guide_cache.is_empty():
		return _guide_cache
	var result: Array = []
	# Continuous plywood/cabinet boundary. The open bottom is the trough. The
	# skill shot is tuned against these exact facets, so the ball keeps them
	# while the cabinet draws the spline through the same points (within 1.5 units).
	var cabinet := PackedVector2Array([
		Vector2(233, 979), Vector2(171, 950), Vector2(94, 903), Vector2(32, 843),
		Vector2(16, 801), Vector2(16, 292), Vector2(19, 239),
		Vector2(30, 184), Vector2(52, 137), Vector2(87, 97),
		Vector2(132, 70), Vector2(185, 52), Vector2(255, 42),
		Vector2(347, 37), Vector2(418, 40), Vector2(461, 47),
		Vector2(495, 62), Vector2(522, 87), Vector2(539, 119),
		Vector2(546, 155), Vector2(548, 196), Vector2(548, 938),
		Vector2(508, 938), Vector2(508, 741), Vector2(502, 731)
	])
	_faceted(result, cabinet, 4.0, "outer", "cabinet", 1, [21, 22, 23])
	_guide(result, smooth(PackedVector2Array([
		Vector2(279, 979), Vector2(341, 950), Vector2(417, 903), Vector2(478, 843),
		Vector2(498, 801), Vector2(502, 731), Vector2(505, 472),
		Vector2(507, 210), Vector2(506, 160)
	])), 3.5, "outer", "shooter_wall", 0)
	_guide(result, PackedVector2Array([SHOOTER_GATE_A, SHOOTER_GATE_B]), 1.6, "gate", "gate", 0)
	# Return guides touch the bat pivots so a slow feed rolls cleanly onto the rubber.
	_guide(result, smooth(PackedVector2Array([
		Vector2(48, 647), Vector2(48, 714), Vector2(54, 757),
		Vector2(68, 780), Vector2(101, 808), Vector2(152, 835)
	])), 4.0, "lane", "inlane", 0)
	_guide(result, smooth(PackedVector2Array([
		Vector2(465, 647), Vector2(469, 714), Vector2(459, 757),
		Vector2(443, 780), Vector2(410, 808), Vector2(359, 835)
	])), 4.0, "lane", "inlane", 0)
	# Only the long face is the switch rubber. The two short sides are passive.
	for side in 2:
		var triangle := sling_triangle(side)
		_guide(result, triangle, 5.0, "guide", "sling_body", 0)
		_guide(result, PackedVector2Array([triangle[0], triangle[2]]), 5.0, "sling", "sling_face", 0, side)
	# The entry to the outside loop has one spinner spindle.
	_guide(result, smooth(PackedVector2Array([
		Vector2(91, 372), Vector2(84, 325), Vector2(69, 268),
		Vector2(66, 228), Vector2(74, 190), Vector2(89, 160),
		Vector2(104, 131), Vector2(131, 110)
	])), 3.5, "guide", "orbit", 0)
	# A crescent rail separates the nest from the orbit. Balls can enter beneath
	# either end, rally between pop skirts and escape through the approach lanes.
	_faceted(result, (PackedVector2Array([
		Vector2(131, 110), Vector2(162, 102), Vector2(199, 94)
	])), 3.5, "nest_guide", "orbit", 0)
	# A break at the crest drops softer orbit shots into the pop nest.
	_faceted(result, (PackedVector2Array([
		Vector2(243, 94), Vector2(288, 103),
		Vector2(306, 120), Vector2(316, 143), Vector2(318, 170),
		Vector2(314, 196), Vector2(308, 222), Vector2(296, 247),
		Vector2(277, 268), Vector2(240, 286)
	])), 3.5, "nest_guide", "orbit", 0)
	_faceted(result, (PackedVector2Array([
		Vector2(69, 268), Vector2(85, 280), Vector2(105, 288),
		Vector2(129, 294), Vector2(159, 301)
	])), 3.5, "nest_guide", "orbit", 0)
	# Four rounded wire hangers separate three pass-through switch lanes.
	for x in [130, 176, 222, 268]:
		_guide(result, smooth(PackedVector2Array([
			Vector2(x + 3, 328), Vector2(x, 348), Vector2(x, 371)
		])), 3.2, "rollover_guide", "lane_guide", 0)
	# Sweep the fast outside-orbit exit back onto the playfield before the outlane.
	_guide(result, smooth(PackedVector2Array([
		Vector2(16, 407), Vector2(19, 442), Vector2(27, 473),
		Vector2(39, 501), Vector2(55, 528), Vector2(76, 552)
	])), 3.0, "guide", "orbit", 0)
	# The paired keeper pins retain the captive ball while leaving its nose exposed.
	var track := buffer()
	var sideways := Vector2(-track.axis.y, track.axis.x)
	for side in [-1.0, 1.0]:
		var offset: Vector2 = sideways * side
		_guide(result, PackedVector2Array([
			track.home - track.axis * 3.0 + offset * 10.0,
			track.home + track.axis * 3.0 + offset * 17.0,
			track.end + track.axis * 8.0 + offset * 17.0
		]), 2.5, "buffer_guide", "buffer", 0)
	_guide(result, PackedVector2Array([
		track.end + track.axis * 8.0 - sideways * 17.0,
		track.end + track.axis * 8.0 + sideways * 17.0
	]), 2.5, "buffer_guide", "buffer", 0)
	# Floor rails at the ramp throat. Raised parts of the ramp can be shot underneath.
	_guide(result, smooth(PackedVector2Array([
		Vector2(325, 510), Vector2(350, 433), Vector2(365, 395)
	])), 3.2, "ramp", "ramp", 0)
	_guide(result, smooth(PackedVector2Array([
		Vector2(377, 520), Vector2(401, 445), Vector2(415, 401)
	])), 3.2, "ramp", "ramp", 0)
	_guide_cache = result
	return result


static func walls() -> Array:
	var result: Array = []
	for guide in guides():
		var points: PackedVector2Array = guide.points
		for index in range(1, points.size()):
			result.append({"a": points[index - 1], "b": points[index], "r": guide.r, "kind": guide.kind, "id": guide.id})
	return result


static func sling_triangle(side: int) -> PackedVector2Array:
	var points := PackedVector2Array(SLING_LEFT)
	if side == 1:
		for i in points.size():
			points[i].x = 511.0 - points[i].x
	return points


static func bumpers() -> Array:
	return [
		{"pos": Vector2(155, 165), "r": 29.0},
		{"pos": Vector2(249, 158), "r": 32.0},
		{"pos": Vector2(205, 240), "r": 30.0}
	]


static func rollovers() -> Array:
	var lanes: Array = []
	for id in 3:
		var pos := Vector2(153 + 46 * id, 353)
		lanes.append({"id": id, "pos": pos, "a": pos - Vector2(20, 0), "b": pos + Vector2(20, 0)})
	return lanes


static func buffer() -> Dictionary:
	var home := Vector2(146, 579)
	var axis := Vector2(-35, -50).normalized()
	var travel := 57.0
	return {"home": home, "axis": axis, "end": home + axis * travel, "travel": travel, "r": BALL_RADIUS}


static func targets() -> Array:
	return [
		{"a": Vector2(61, 463), "b": Vector2(81, 449), "id": 0},
		{"a": Vector2(88, 444), "b": Vector2(108, 430), "id": 1},
		{"a": Vector2(115, 425), "b": Vector2(135, 411), "id": 2}
	]


static func spinner() -> Dictionary:
	return {"a": Vector2(23, 367), "b": Vector2(89, 367)}


static func ramp_path() -> PackedVector2Array:
	return smooth(PackedVector2Array([
		Vector2(351, 515), Vector2(372, 449), Vector2(390, 401),
		Vector2(398, 363), Vector2(395, 339), Vector2(385, 310)
	]))


static func rail_path() -> PackedVector2Array:
	return smooth(PackedVector2Array([
		Vector2(366, 254), Vector2(358, 229), Vector2(356, 201),
		Vector2(360, 173), Vector2(371, 152), Vector2(386, 138),
		Vector2(404, 132), Vector2(424, 135), Vector2(438, 145),
		Vector2(451, 163), Vector2(459, 191), Vector2(463, 227),
		Vector2(466, 300), Vector2(466, 426), Vector2(462, 554),
		Vector2(452, 618), Vector2(443, 645), Vector2(436, 666),
		Vector2(433, 686), Vector2(434, 706)
	]))


static func rail_elevation(progress: float) -> float:
	return lerpf(RAIL_HEIGHT, 0.0, smoothstep(0.78, 1.0, progress))


## Resamples a control polyline as a centripetal Catmull-Rom spline. The curve
## passes through every control point. Indices in sharp keep a hard corner.
static func smooth(points: PackedVector2Array, sharp: Array = [], spacing := SPLINE_SPACING) -> PackedVector2Array:
	var count := points.size()
	if count < 3:
		return points
	var dense := PackedVector2Array([points[0]])
	for i in count - 1:
		var p1 := points[i]
		var p2 := points[i + 1]
		var p0 := points[i - 1] if i > 0 and not sharp.has(i) else p1 * 2.0 - p2
		var p3 := points[i + 2] if i + 2 < count and not sharp.has(i + 1) else p2 * 2.0 - p1
		var steps := maxi(1, ceili(p1.distance_to(p2) / spacing))
		for s in range(1, steps + 1):
			dense.append(_centripetal(p0, p1, p2, p3, float(s) / steps))
	return _simplify(dense, SPLINE_TOLERANCE)


static func _centripetal(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, f: float) -> Vector2:
	var t0 := 0.0
	var t1 := t0 + maxf(sqrt(p0.distance_to(p1)), 0.001)
	var t2 := t1 + maxf(sqrt(p1.distance_to(p2)), 0.001)
	var t3 := t2 + maxf(sqrt(p2.distance_to(p3)), 0.001)
	var t := lerpf(t1, t2, f)
	var a1 := p0 * ((t1 - t) / (t1 - t0)) + p1 * ((t - t0) / (t1 - t0))
	var a2 := p1 * ((t2 - t) / (t2 - t1)) + p2 * ((t - t1) / (t2 - t1))
	var a3 := p2 * ((t3 - t) / (t3 - t2)) + p3 * ((t - t2) / (t3 - t2))
	var b1 := a1 * ((t2 - t) / (t2 - t0)) + a2 * ((t - t0) / (t2 - t0))
	var b2 := a2 * ((t3 - t) / (t3 - t1)) + a3 * ((t - t1) / (t3 - t1))
	return b1 * ((t2 - t) / (t2 - t1)) + b2 * ((t - t1) / (t2 - t1))


## Drops samples that lie within tolerance of the chord, so long straight walls
## stay single segments while tight curves keep their resolution.
static func _simplify(points: PackedVector2Array, tolerance: float) -> PackedVector2Array:
	if points.size() < 3:
		return points
	var kept := PackedVector2Array([points[0]])
	var anchor := 0
	var index := 2
	while index < points.size():
		var a := points[anchor]
		var b := points[index]
		var chord := b - a
		var length := chord.length()
		var straight := true
		for k in range(anchor + 1, index):
			var offset := points[k] - a
			var deviation := absf(chord.cross(offset)) / length if length > 0.001 else offset.length()
			if deviation > tolerance:
				straight = false
				break
		if not straight:
			anchor = index - 1
			kept.append(points[anchor])
		index += 1
	kept.append(points[-1])
	return kept


## A curve whose contact keeps its tuned control facets. Only the drawing is smoothed.
static func _faceted(result: Array, controls: PackedVector2Array, radius: float, kind: String, style: String, face: int, sharp: Array = []) -> void:
	_guide(result, controls, radius, kind, style, face)
	result[-1].visual = smooth(controls, sharp)


static func _guide(result: Array, points: PackedVector2Array, radius: float, kind: String, style: String, face: int, id := -1) -> void:
	result.append({"points": points, "visual": points, "r": radius, "kind": kind, "style": style, "face": face, "id": id})
