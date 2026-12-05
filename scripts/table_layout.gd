class_name TableLayout
extends RefCounted
## Dimensions are table units, with +Y toward the player. Elevation is measured from the wood.

const BALL_RADIUS := 9.5
const PLUNGER_POS := Vector2(528, 911)
const RAIL_HEIGHT := 44.0
const SHOOTER_GATE_A := Vector2(506, 160)
const SHOOTER_GATE_B := Vector2(539, 128)
const LEFT_PIVOT := Vector2(151, 844)
const RIGHT_PIVOT := Vector2(360, 844)
const FLIPPER_LENGTH := 86.0
const MULTIBALL_EJECT := Vector2(87, 476)


static func walls() -> Array:
	var result: Array = []
	# Continuous plywood/cabinet boundary. The open bottom is the trough.
	_chain(result, PackedVector2Array([
		Vector2(233, 979), Vector2(171, 950), Vector2(94, 903), Vector2(32, 843),
		Vector2(16, 801), Vector2(16, 292), Vector2(19, 239),
		Vector2(30, 184), Vector2(52, 137), Vector2(87, 97),
		Vector2(132, 70), Vector2(185, 52), Vector2(255, 42),
		Vector2(347, 37), Vector2(418, 40), Vector2(461, 47),
		Vector2(495, 62), Vector2(522, 87), Vector2(539, 119),
		Vector2(546, 155), Vector2(548, 196), Vector2(548, 938),
		Vector2(508, 938), Vector2(508, 741), Vector2(502, 731)
	]), 4.0, "outer")
	_chain(result, PackedVector2Array([
		Vector2(279, 979), Vector2(341, 950), Vector2(417, 903), Vector2(478, 843),
		Vector2(498, 801), Vector2(502, 731), Vector2(505, 472),
		Vector2(507, 210), Vector2(506, 160)
	]), 3.5, "outer")
	_chain(result, PackedVector2Array([
		SHOOTER_GATE_A, SHOOTER_GATE_B
	]), 1.6, "gate")
	# Return guides touch the bat pivots so a slow feed rolls cleanly onto the rubber.
	_chain(result, PackedVector2Array([
		Vector2(48, 647), Vector2(48, 714), Vector2(54, 757),
		Vector2(68, 780), Vector2(101, 808), Vector2(152, 835)
	]), 4.0, "lane")
	_chain(result, PackedVector2Array([
		Vector2(465, 647), Vector2(469, 714), Vector2(459, 757),
		Vector2(443, 780), Vector2(410, 808), Vector2(359, 835)
	]), 4.0, "lane")
	# Only the long face is the switch rubber. The two short sides are passive.
	var left := PackedVector2Array([Vector2(87, 683), Vector2(91, 736), Vector2(144, 770)])
	var right := PackedVector2Array([Vector2(424, 683), Vector2(420, 736), Vector2(367, 770)])
	for side in 2:
		var triangle: PackedVector2Array = left if side == 0 else right
		_chain(result, triangle, 5.0, "guide")
		_chain(result, PackedVector2Array([triangle[0], triangle[2]]), 5.0, "sling", side)
	# The entry to the outside loop has one spinner spindle.
	_chain(result, PackedVector2Array([
		Vector2(91, 372), Vector2(84, 325), Vector2(69, 268),
		Vector2(66, 228), Vector2(74, 190), Vector2(89, 160),
		Vector2(104, 131), Vector2(131, 110)
	]), 3.5, "guide")
	# A crescent rail separates the nest from the orbit. Balls can enter beneath
	# either end, rally between pop skirts and escape through the approach lanes.
	_chain(result, PackedVector2Array([
		Vector2(131, 110), Vector2(162, 102), Vector2(199, 94)
	]), 3.5, "nest_guide")
	# A break at the crest drops softer orbit shots into the pop nest.
	_chain(result, PackedVector2Array([
		Vector2(243, 94), Vector2(288, 103),
		Vector2(306, 120), Vector2(316, 143), Vector2(318, 170),
		Vector2(314, 196), Vector2(308, 222), Vector2(296, 247),
		Vector2(277, 268), Vector2(240, 286)
	]), 3.5, "nest_guide")
	_chain(result, PackedVector2Array([
		Vector2(69, 268), Vector2(85, 280), Vector2(105, 288),
		Vector2(129, 294), Vector2(159, 301)
	]), 3.5, "nest_guide")
	# Four rounded wire hangers separate three pass-through switch lanes.
	for x in [130, 176, 222, 268]:
		_chain(result, PackedVector2Array([
			Vector2(x + 3, 328), Vector2(x, 348), Vector2(x, 371)
		]), 3.2, "rollover_guide")
	# Sweep the fast outside-orbit exit back onto the playfield before the outlane.
	_chain(result, PackedVector2Array([
		Vector2(16, 407), Vector2(19, 442), Vector2(27, 473),
		Vector2(39, 501), Vector2(55, 528), Vector2(76, 552)
	]), 3.0, "guide")
	# The paired keeper pins retain the captive ball while leaving its nose exposed.
	var track := buffer()
	var sideways := Vector2(-track.axis.y, track.axis.x)
	for side in [-1.0, 1.0]:
		var offset: Vector2 = sideways * side
		_chain(result, PackedVector2Array([
			track.home - track.axis * 3.0 + offset * 10.0,
			track.home + track.axis * 3.0 + offset * 17.0,
			track.end + track.axis * 8.0 + offset * 17.0
		]), 2.5, "buffer_guide")
	_chain(result, PackedVector2Array([
		track.end + track.axis * 8.0 - sideways * 17.0,
		track.end + track.axis * 8.0 + sideways * 17.0
	]), 2.5, "buffer_guide")
	# Floor rails at the ramp throat. Raised parts of the ramp can be shot underneath.
	_chain(result, PackedVector2Array([
		Vector2(325, 510), Vector2(350, 433), Vector2(365, 395)
	]), 3.2, "ramp")
	_chain(result, PackedVector2Array([
		Vector2(377, 520), Vector2(401, 445), Vector2(415, 401)
	]), 3.2, "ramp")
	return result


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
	return PackedVector2Array([
		Vector2(351, 515), Vector2(372, 449), Vector2(390, 401),
		Vector2(398, 363), Vector2(395, 339), Vector2(385, 310)
	])


static func rail_path() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(366, 254), Vector2(358, 229), Vector2(356, 201),
		Vector2(360, 173), Vector2(371, 152), Vector2(386, 138),
		Vector2(404, 132), Vector2(424, 135), Vector2(438, 145),
		Vector2(451, 163), Vector2(459, 191), Vector2(463, 227),
		Vector2(466, 300), Vector2(466, 426), Vector2(462, 554),
		Vector2(452, 618), Vector2(443, 645), Vector2(436, 666),
		Vector2(433, 686), Vector2(434, 706)
	])


static func rail_elevation(progress: float) -> float:
	return lerpf(RAIL_HEIGHT, 0.0, smoothstep(0.78, 1.0, progress))


static func _chain(result: Array, points: PackedVector2Array, radius: float, kind: String, id := -1) -> void:
	for index in range(1, points.size()):
		result.append({"a": points[index - 1], "b": points[index], "r": radius, "kind": kind, "id": id})
