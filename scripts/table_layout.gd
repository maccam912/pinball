class_name TableLayout
extends RefCounted
## Dimensions are table units, with +Y toward the player. Elevation is measured from the wood.

const BALL_RADIUS := 9.5
const PLUNGER_POS := Vector2(528, 911)
const RAIL_HEIGHT := 44.0
const LEFT_PIVOT := Vector2(151, 844)
const RIGHT_PIVOT := Vector2(360, 844)
const FLIPPER_LENGTH := 81.0
const MULTIBALL_EJECT := Vector2(87, 476)


static func walls() -> Array:
	var result: Array = []
	# Continuous plywood/cabinet boundary. The open bottom is the trough.
	_chain(result, PackedVector2Array([
		Vector2(174, 977), Vector2(95, 912), Vector2(32, 844),
		Vector2(16, 801), Vector2(16, 292), Vector2(19, 239),
		Vector2(30, 184), Vector2(52, 137), Vector2(87, 97),
		Vector2(132, 70), Vector2(185, 52), Vector2(255, 42),
		Vector2(347, 37), Vector2(418, 40), Vector2(461, 47),
		Vector2(495, 62), Vector2(522, 87), Vector2(539, 119),
		Vector2(546, 155), Vector2(548, 196), Vector2(548, 938),
		Vector2(508, 938), Vector2(508, 741), Vector2(502, 731)
	]), 4.0, "outer")
	_chain(result, PackedVector2Array([
		Vector2(340, 977), Vector2(416, 914), Vector2(478, 845),
		Vector2(498, 801), Vector2(502, 731), Vector2(505, 472),
		Vector2(507, 210), Vector2(506, 160)
	]), 3.5, "outer")
	_chain(result, PackedVector2Array([
		Vector2(506, 160), Vector2(539, 128)
	]), 1.6, "gate")
	# Return guides touch the bat pivots so a slow feed rolls cleanly onto the rubber.
	_chain(result, PackedVector2Array([
		Vector2(55, 658), Vector2(52, 716), Vector2(56, 758),
		Vector2(68, 780), Vector2(101, 808), Vector2(152, 835)
	]), 4.0, "lane")
	_chain(result, PackedVector2Array([
		Vector2(456, 658), Vector2(459, 716), Vector2(455, 758),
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
		Vector2(112, 138)
	]), 3.5, "guide")
	# Sweep the fast outside-orbit exit back onto the playfield before the outlane.
	_chain(result, PackedVector2Array([
		Vector2(16, 407), Vector2(19, 442), Vector2(27, 473),
		Vector2(39, 501), Vector2(55, 528), Vector2(76, 552)
	]), 3.0, "guide")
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
		{"pos": Vector2(135, 208), "r": 29.0},
		{"pos": Vector2(276, 174), "r": 32.0},
		{"pos": Vector2(220, 301), "r": 30.0}
	]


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
