extends Node

const Game = preload("res://scripts/game.gd")
const View = preload("res://scripts/table_view.gd")
const Hud = preload("res://scripts/cabinet_hud.gd")
const Sound = preload("res://scripts/table_audio.gd")
const Refresh = preload("res://scripts/android_refresh.gd")
var records_path := "user://cabinet.cfg"

var game := Game.new()
var view := View.new()
var hud := Hud.new()
var audio := Sound.new()
var pointers := {}
var down := [false, false]
var pulse := [0.0, 0.0]
var shake := Vector2.ZERO
var shake_time := 0.0
var _rules_from_menu := false
var _frame_info := {"targets":0,"state":"attract","time":0.0,"charge":0.0,"spinner_angle":0.0,"lamps":{},"ball_save":false,"multiball":false,"signals":0}
var _ready_for_input := false

func _ready() -> void:
	Input.use_accumulated_input = false
	add_child(view)
	view.setup()
	add_child(audio)
	audio.setup()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.game = game
	_load_records()
	game.sound.connect(audio.play_event)
	game.record_changed.connect(_save_records)
	game.shaker.connect(_shake)
	get_viewport().size_changed.connect(_safe_area)
	_safe_area()
	_ready_for_input = true

func _load_records() -> void:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(records_path) and cfg.load(records_path) == OK:
		game.best = maxi(0,int(cfg.get_value("machine","best",0)))
		game.credits = maxi(0,int(cfg.get_value("machine","credits",0)))
		hud.learned_sides = int(cfg.get_value("machine","learned_flippers",0)) & 3
		hud.sound_on = bool(cfg.get_value("machine","sound",true))
		hud.haptics_on = bool(cfg.get_value("machine","haptics",true))
		hud.target_fps = 60 if int(cfg.get_value("machine","fps",120)) == 60 else 120
	audio.set_enabled(hud.sound_on)
	audio.set_haptics_enabled(hud.haptics_on)
	Engine.max_fps = hud.target_fps
	Refresh.apply(hud.target_fps)

func _save_records() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("machine","best",game.best)
	cfg.set_value("machine","credits",game.credits)
	cfg.set_value("machine","sound",hud.sound_on)
	cfg.set_value("machine","learned_flippers",hud.learned_sides)
	cfg.set_value("machine","haptics",hud.haptics_on)
	cfg.set_value("machine","fps",hud.target_fps)
	if cfg.save(records_path) != OK:
		push_warning("Could not save cabinet records.")

func _safe_area() -> void:
	if not OS.has_feature("mobile"):
		return
	var screen := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if screen.y > 0 and safe.size.y > 0:
		var factor := get_viewport().get_visible_rect().size.y / screen.y
		hud.safe_top = maxf(0,safe.position.y * factor)
		hud.safe_bottom = maxf(0,(screen.y-safe.end.y)*factor)
		view.set_safe_insets(hud.safe_top,hud.safe_bottom)

func _process(dt: float) -> void:
	var left: bool = down[0] or pulse[0] > 0.0
	var right: bool = down[1] or pulse[1] > 0.0
	game.advance(dt,left,right)
	for i in 2:
		pulse[i] = maxf(0.0, pulse[i]-dt)
	_frame_info.targets = game.targets
	_frame_info.signals = int((game.targets & 1) != 0) + int((game.targets & 2) != 0) + int((game.targets & 4) != 0)
	_frame_info.state = game.state
	_frame_info.time = game.time
	_frame_info.charge = game.charge
	_frame_info.spinner_angle = game.sim.spinner_angle
	_frame_info.lamps = game.lamps
	_frame_info.ball_save = game.ball_save_lit()
	_frame_info.save_left = game.save_left
	_frame_info.rollover_mask = game.rollover_mask
	_frame_info.bonus_multiplier = game.bonus_multiplier
	_frame_info.multiball = game.multiball
	view.sync(game.sim, _frame_info, dt if not game.paused else 0.0)
	if shake_time > 0.0:
		shake_time = maxf(0,shake_time - dt)
		var camera := get_viewport().get_camera_3d()
		if camera:
			var displacement := sin(shake_time * 78.0) * shake_time * 29.0
			camera.h_offset = shake.x * displacement
			camera.v_offset = -shake.y * displacement
	var fastest := 0.0
	var pan := 0.0
	if not game.paused:
		for ball in game.sim.balls:
			if ball.state == "free" and ball.vel.length_squared() > fastest * fastest:
				fastest = ball.vel.length()
				pan = clampf((ball.pos.x-280.0)/280.0,-1,1)
	audio.set_ball_motion(fastest,pan)
	if not game.paused and hud.coach_age >= 0.0 and hud.coach_age < 7.5:
		hud.coach_age += minf(dt,0.08)
	hud.refresh()

func _shake(direction: Vector2) -> void:
	if shake.length() * shake_time > direction.length() * 0.16:
		return
	shake = direction
	shake_time = 0.16

func _input(event: InputEvent) -> void:
	if not _ready_for_input:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index,event.position)
		else:
			_release(event.index,event.canceled)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(-1,event.position)
		else:
			_release(-1,false)
	elif event is InputEventKey and not event.echo:
		_key(event)

func _start_game() -> void:
	if game.state in ["attract","over"]:
		hud.coach_age = 0.0 if hud.learned_sides != 3 else -1.0
		game.start_game()

func _key(event: InputEventKey) -> void:
	var id := -100-int(event.keycode)
	if not event.pressed:
		_release(id,false)
		return
	match event.keycode:
		KEY_ESCAPE,KEY_P:
			_toggle_menu()
		KEY_ENTER,KEY_KP_ENTER:
			if hud.sheet != "":
				_close_sheet()
			else:
				_start_game()
		KEY_SPACE:
			if game.paused:
				return
			if game.state == "ready":
				_register(id,"plunger")
			elif game.state in ["attract","over"]:
				_start_game()
			else:
				game.nudge(Vector2.UP)
		KEY_LEFT,KEY_Z:
			_register(id,"left")
		KEY_RIGHT,KEY_SLASH:
			_register(id,"right")
		KEY_UP,KEY_N:
			game.nudge(Vector2.UP)

func _press(id: int, pos: Vector2) -> void:
	if pointers.has(id):
		_release(id,true)
	var action := hud.hit_test(pos)
	match action:
		"menu":
			_toggle_menu()
		"rules":
			_rules_from_menu = hud.sheet == "menu"
			_open_sheet("rules")
		"close":
			_close_sheet()
		"sound":
			hud.sound_on = not hud.sound_on
			audio.set_enabled(hud.sound_on)
			audio.play_event("target",0.65)
			_save_records()
		"haptics":
			hud.haptics_on = not hud.haptics_on
			audio.set_haptics_enabled(hud.haptics_on)
			audio.play_event("sling",0.45)
			_save_records()
		"fps":
			hud.target_fps = 60 if hud.target_fps == 120 else 120
			Engine.max_fps = hud.target_fps
			Refresh.apply(hud.target_fps)
			_save_records()
		"start":
			_start_game()
		"nudge":
			game.nudge(Vector2.UP)
		"left","right","plunger":
			_register(id,action)

func _register(id: int, action: String) -> void:
	if game.paused or game.state not in ["ready","live"]:
		return
	if action == "plunger":
		if game.charging:
			return
		game.pull()
	pointers[id] = action
	if action == "left" or action == "right":
		var bit := 1 if action == "left" else 2
		if not hud.learned_sides & bit:
			hud.learned_sides |= bit
			_save_records.call_deferred()
	_update_buttons()

func _release(id: int, canceled: bool) -> void:
	if not pointers.has(id):
		return
	var action: String = pointers[id]
	pointers.erase(id)
	if action == "plunger":
		if canceled:
			game.charging = false
			game.charge = 0.0
		else:
			game.release_plunger()
	_update_buttons()

func _update_buttons() -> void:
	var next := [false,false]
	for action in pointers.values():
		if action == "left":
			next[0] = true
		elif action == "right":
			next[1] = true
	for i in 2:
		if next[i] != down[i]:
			down[i] = next[i]
			if down[i]:
				pulse[i] = 0.032
				game.flip_lane(-1 if i == 0 else 1)
			if game.state in ["ready","live"]:
				audio.play_event("flip_up" if down[i] else "flip_down",1.0,-0.75 if i == 0 else 0.75)

func _clear_input() -> void:
	pointers.clear()
	down = [false,false]
	pulse = [0.0,0.0]
	game.charging = false
	game.charge = 0.0

func _open_sheet(which: String) -> void:
	_clear_input()
	game.paused = true
	hud.sheet = which

func _close_sheet() -> void:
	if hud.sheet == "rules" and _rules_from_menu:
		hud.sheet = "menu"
		_rules_from_menu = false
		return
	hud.sheet = ""
	game.paused = false

func _toggle_menu() -> void:
	if hud.sheet != "":
		_close_sheet()
	else:
		_open_sheet("menu")

func _notification(what: int) -> void:
	if not _ready_for_input:
		return
	if what == NOTIFICATION_APPLICATION_RESUMED:
		Refresh.apply(hud.target_fps)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_toggle_menu()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_input()
		if game.state not in ["attract","over"] and hud.sheet == "":
			_open_sheet("menu")
