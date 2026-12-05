extends SceneTree

const Cabinet = preload("res://scripts/main.gd")
var cabinet
var failures := 0

func _initialize() -> void:
	call_deferred("_check_input")

func _check_input() -> void:
	cabinet = Cabinet.new()
	cabinet.records_path = OS.get_temp_dir().path_join("dispatch-input-%s.cfg" % OS.get_process_id())
	root.add_child(cabinet)
	await process_frame
	var hud = cabinet.hud
	var h: float = hud._height()
	_tap(1,Vector2(100,h-32))
	_check(cabinet.game.state == "attract","Only the lit backglass start control should accept the quarter.")
	_tap(1,Vector2(117,82))
	_check(cabinet.game.state == "ready","Quarter starts ball one.")
	hud.coach_age = 2.5
	_check(hud._coach_alpha() > 0.9 and hud.learned_sides == 0,"A first game should gently teach both flippers after a short delay.")
	_check(hud.hit_test(hud._origin()+Vector2(160,h-35)*hud._unit()) == "left","The left side remains a flipper during a serve.")
	_down(3,Vector2(499,h-27))
	cabinet.game.advance(0.05,false,false)
	_up(3)
	_check(cabinet.game.state == "live","Touch plunger fires on release.")
	_down(1,Vector2(100,h*0.66))
	_check(hud.learned_sides == 1,"The first left touch should dismiss only the left hint.")
	_down(2,Vector2(420,h*0.66))
	_check(cabinet.down == [true,true],"Independent fingers must hold both bats.")
	_down(7,Vector2(90,h*0.70))
	_up(1)
	_check(cabinet.down == [true,true],"Lifting one of two left-side fingers must keep the left bat engaged.")
	_up(7)
	_check(cabinet.down == [false,true],"Right bat stays engaged when the left side releases.")
	var dir := Vector2(350,h*0.60)
	_drag(2,dir)
	_check(cabinet.down[1] and cabinet.game._nudges.is_empty(),"Moving a flipper finger should preserve ownership without nudging.")
	_drag(2,dir-Vector2(50,40))
	_check(cabinet.game._nudges.is_empty(),"Dragging must never nudge.")
	_tap(6,Vector2(270,h-27))
	_check(cabinet.game._nudges.size() == 1,"Only the small center nudge button should nudge.")
	_check(hud.learned_sides == 3,"Both hints dismiss independently after learning both flippers.")
	_tap(4,Vector2(505,38))
	var t: float = cabinet.game.time
	cabinet.game.advance(0.05,true,true)
	_check(cabinet.game.paused and cabinet.game.time == t and cabinet.down == [false,false],"Opening menu should pause time and release touches.")
	var y: float = hud._sheet_top(h)
	_tap(4,Vector2(120,y+151))
	_check(not hud.sound_on,"The sound setting can be toggled from the menu.")
	_tap(4,Vector2(120,y+345))
	_check(hud.sheet == "rules","Cabinet menu opens the rule card.")
	_tap(4,Vector2(120,y+496))
	_check(hud.sheet == "menu","Returning from the nested rule card preserves the pause.")
	_tap(4,Vector2(120,y+496))
	_check(not cabinet.game.paused,"Resume returns to play.")
	cabinet._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(cabinet.game.paused,"Leaving the Android activity must pause the game.")
	var cfg := ConfigFile.new()
	_check(cfg.load(cabinet.records_path) == OK and cfg.get_value("machine","sound",true) == false,"Cabinet settings should survive app restarts.")
	DirAccess.remove_absolute(cabinet.records_path)
	cabinet.queue_free()
	# Let the audio mixer retire the stopped voices before ending the process.
	await create_timer(0.25).timeout
	if failures == 0:
		print("Cabinet touchscreen, menu, lifecycle, and persistence checks passed.")
	quit(1 if failures else 0)

func _touch(id: int, pos: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = cabinet.hud._origin()+pos*cabinet.hud._unit()
	event.pressed = pressed
	root.push_input(event,true)

func _down(id: int,pos: Vector2) -> void:
	_touch(id,pos,true)

func _up(id: int) -> void:
	_touch(id,Vector2.ZERO,false)

func _tap(id: int,pos: Vector2) -> void:
	_down(id,pos)
	_up(id)

func _drag(id: int,pos: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = id
	event.position = cabinet.hud._origin()+pos*cabinet.hud._unit()
	root.push_input(event,true)

func _check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failures += 1
