class_name TableAudio
extends Node

## The impact samples, rolling loop and station calls were synthesized for this machine.
const SOUNDS := {
	"flip_up_l": preload("res://audio/flip_up_l.wav"),
	"flip_up_r": preload("res://audio/flip_up_r.wav"),
	"flip_down_l": preload("res://audio/flip_down_l.wav"),
	"flip_down_r": preload("res://audio/flip_down_r.wav"),
	"flipper": preload("res://audio/flipper.wav"),
	"rollover": preload("res://audio/rollover.wav"),
	"switch_bank": preload("res://audio/switch_bank.wav"),
	"match_tick": preload("res://audio/match_tick.wav"),
	"buffer_hit": preload("res://audio/flipper.wav"),
	"buffer": preload("res://audio/buffer.wav"),
	"match_stop": preload("res://audio/match_stop.wav"),
	"bumper": preload("res://audio/bumper.wav"),
	"sling": preload("res://audio/sling.wav"),
	"wall": preload("res://audio/wall.wav"),
	"target": preload("res://audio/target.wav"),
	"spinner": preload("res://audio/spinner.wav"),
	"ramp": preload("res://audio/ramp.wav"),
	"rail": preload("res://audio/rail.wav"),
	"orbit": preload("res://audio/orbit.wav"),
	"plunge": preload("res://audio/plunge.wav"),
	"nudge": preload("res://audio/nudge.wav"),
	"drain": preload("res://audio/drain.wav"),
	"coin": preload("res://audio/coin.wav"),
	"start": preload("res://audio/start.wav"),
	"tilt_warning": preload("res://audio/tilt_warning.wav"),
	"tilt": preload("res://audio/tilt.wav"),
	"match": preload("res://audio/match.wav"),
	"replay": preload("res://audio/knock.wav"),
	"multiball": preload("res://audio/multiball.wav"),
	"ball_save": preload("res://audio/ball_save.wav"),
	"jackpot": preload("res://audio/jackpot.wav"),
	"lock": preload("res://audio/lock.wav"),
	"whistle": preload("res://audio/whistle.wav"),
}
const ROLL: AudioStreamWAV = preload("res://audio/rolling.wav")
const VOLUME_DB := {
	"wall": -15., "flipper": -12., "flip_down_l": -11., "flip_down_r": -11.,
	"flip_up_l": -5.5, "flip_up_r": -5.5, "spinner": -10., "lock": -9.,
	"rail": -10., "orbit": -9., "match_tick": -11., "buffer_hit": -8.0, "buffer": -4.5, "match_stop": -6., "rollover": -10., "switch_bank": -6., "bumper": -3., "replay": -2., "nudge": -8.,
	"ramp": -8., "drain": -7., "sling": -7., "target": -8., "tilt_warning": -10.,
}
const QUIET_MS := {"wall": 56, "flipper": 43, "spinner": 58, "rail": 65, "sling": 30, "bumper": 22}
const HAPTIC_MS := {"flip_up": 10, "bumper": 23, "sling": 14, "rollover": 7, "switch_bank": 20, "buffer": 24, "nudge": 19, "replay": 38, "tilt": 44, "plunge": 16}
const HAPTIC_AMPLITUDE := {"flip_up": .27, "bumper": .58, "sling": .31, "rollover": .15, "switch_bank": .34, "buffer": .53, "nudge": .31, "replay": .68, "tilt": .47, "plunge": .24}
const CALLS := ["multiball", "ball_save", "switch_bank", "jackpot", "lock", "start", "match", "replay", "tilt", "tilt_warning", "whistle"]
const VOICES := 14
const CENTER_BUS := &"Dispatch Cabinet"
const LEFT_BUS := &"Dispatch Left"
const RIGHT_BUS := &"Dispatch Right"

var _enabled := true
var _haptics := true
var _is_mobile := false
var _rng := RandomNumberGenerator.new()
var _voices: Array[AudioStreamPlayer] = []
var _priorities := PackedByteArray()
var _started := PackedInt64Array()
var _last_hit := {}
var _last_haptic_msec := -1000
var _roll: AudioStreamPlayer


func setup() -> void:
	if is_instance_valid(_roll):
		return
	_is_mobile = OS.has_feature("android") or OS.has_feature("ios")
	_rng.randomize()
	_configure_buses()
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	_priorities.resize(VOICES)
	_started.resize(VOICES)
	_roll = AudioStreamPlayer.new()
	var loop := ROLL.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	_roll.stream = loop
	_roll.volume_db = -65.
	_roll.bus = CENTER_BUS
	add_child(_roll)


func _configure_buses() -> void:
	if AudioServer.get_bus_index(CENTER_BUS) == -1:
		AudioServer.add_bus()
		var cabinet := AudioServer.bus_count - 1
		AudioServer.set_bus_name(cabinet, CENTER_BUS)
		AudioServer.set_bus_send(cabinet, &"Master")
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(cabinet, limiter)
	for side: StringName in [LEFT_BUS, RIGHT_BUS]:
		if AudioServer.get_bus_index(side) != -1:
			continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, side)
		AudioServer.set_bus_send(index, CENTER_BUS)
		var panner := AudioEffectPanner.new()
		panner.pan = -.48 if side == LEFT_BUS else .48
		AudioServer.add_bus_effect(index, panner)


func _bus_for(pan: float) -> StringName:
	if pan < -.30:
		return LEFT_BUS
	if pan > .30:
		return RIGHT_BUS
	return CENTER_BUS


func set_enabled(value: bool) -> void:
	_enabled = value
	if not value:
		for voice in _voices:
			voice.stop()
		if is_instance_valid(_roll):
			_roll.stop()


func set_haptics_enabled(value: bool) -> void:
	_haptics = value


func play_event(kind: String, strength: float = 1.0, pan: float = 0.0) -> void:
	if _voices.is_empty() or strength <= 0.0:
		return
	var now := Time.get_ticks_msec()
	if _haptics and _is_mobile and HAPTIC_MS.has(kind) and now - _last_haptic_msec >= 38:
		_last_haptic_msec = now
		Input.vibrate_handheld(HAPTIC_MS[kind], HAPTIC_AMPLITUDE[kind] * clampf(strength, .25, 1.0))
	if not _enabled:
		return
	var cue := kind
	if kind == "flip_up" or kind == "flip_down":
		cue += "_l" if pan <= 0. else "_r"
	if not SOUNDS.has(cue):
		return
	if QUIET_MS.has(cue):
		if now - int(_last_hit.get(cue, -1000)) < int(QUIET_MS[cue]):
			return
		_last_hit[cue] = now
	var priority := 2 if CALLS.has(cue) else 1
	if cue == "wall" or cue == "flipper":
		priority = 0
	var slot := _take_voice(priority)
	if slot < 0:
		return
	var voice := _voices[slot]
	_priorities[slot] = priority
	_started[slot] = now
	voice.stream = SOUNDS[cue]
	voice.bus = _bus_for(pan)
	voice.volume_db = float(VOLUME_DB.get(cue, -6.5)) + linear_to_db(lerpf(.18, 1., clampf(strength, 0., 1.)))
	voice.pitch_scale = 1.0 if priority == 2 else _rng.randf_range(.96, 1.035)
	if cue == "bumper" or cue == "rollover":
		voice.pitch_scale *= 1.0 + 0.16 * pan
	voice.play()


func _take_voice(priority: int) -> int:
	var candidate := -1
	for i in _voices.size():
		if not _voices[i].playing:
			return i
		if _priorities[i] > priority:
			continue
		if candidate < 0 or _priorities[i] < _priorities[candidate] or (_priorities[i] == _priorities[candidate] and _started[i] < _started[candidate]):
			candidate = i
	return candidate


func set_ball_motion(speed: float, pan: float = 0.0) -> void:
	if not is_instance_valid(_roll) or not _enabled:
		return
	if speed < 18.:
		if _roll.playing:
			_roll.stop()
		return
	var pace := clampf(speed / 1000., 0., 1.)
	_roll.volume_db = lerpf(-40., -21., sqrt(pace))
	_roll.pitch_scale = lerpf(.60, 1.82, pace)
	_roll.bus = _bus_for(pan)
	if not _roll.playing:
		_roll.play()
