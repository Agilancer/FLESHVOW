class_name TouchControls
extends CanvasLayer
## On-screen controls for phones and tablets. Appears the moment the game sees a real touch.
##   left thumb   floating stick (appears where you put your thumb) to move
##   right side   drag anywhere to look, including while holding FIRE or ALT
##   buttons      FIRE, ALT, JUMP, DASH, KICK, HOOK, NEXT GUN, PAUSE
## While playing, touches stop pretending to be a mouse, so a tap never fires by accident; in
## menus they act as clicks again so every menu button works with a finger.

const LOOK_SENS := 0.0042
const STICK_R := 105.0
const BONE := Color(0.9, 0.82, 0.66)

var _ctrl: Control
var _buttons: Array = []   # dictionaries: id, label, action, pos, r, hold, look, finger
var _stick_finger := -1
var _stick_base := Vector2.ZERO
var _stick_knob := Vector2.ZERO
var _look_finger := -1
var _look_last := Vector2.ZERO
var _vp := Vector2.ZERO
var _forced := false


func _ready() -> void:
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS
	_forced = "--touch" in OS.get_cmdline_user_args()
	if _forced:
		Game.touch = true
	_ctrl = Control.new()
	_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctrl.draw.connect(_draw_controls)
	add_child(_ctrl)
	visible = false


func _active() -> bool:
	var m: Node = Game.menu
	return Game.touch and Game.player != null and not get_tree().paused and (m == null or m.state == "play")


func _layout() -> void:
	var vp := _ctrl.get_viewport_rect().size
	if vp == _vp and not _buttons.is_empty():
		return
	_vp = vp
	# everything for the right thumb lives in the right-hand fifth of the screen, clear of the
	# barrel, the crosshair and the middle of the view
	var rx := vp.x
	var by := vp.y
	_buttons = [
		_btn("fire", "FIRE", "shoot", Vector2(rx - 165.0, by - 265.0), 84.0, true, true),
		_btn("alt", "ALT", "alt_fire", Vector2(rx - 330.0, by - 222.0), 54.0, true, true),
		_btn("jump", "JUMP", "jump", Vector2(rx - 82.0, by - 430.0), 54.0, false, false),
		_btn("dash", "DASH", "dash", Vector2(rx - 205.0, by - 450.0), 50.0, false, false),
		_btn("kick", "KICK", "kick", Vector2(rx - 82.0, by - 555.0), 46.0, false, false),
		_btn("hook", "HOOK", "hook", Vector2(rx - 200.0, by - 570.0), 46.0, false, false),
		_btn("next", "GUN", "next_weapon", Vector2(rx - 82.0, by - 668.0), 42.0, false, false),
		_btn("pause", "II", "", Vector2(rx * 0.5, 46.0), 30.0, false, false),
		_btn("rise", "RISE AGAIN", "", Vector2(rx * 0.5 - 170.0, by * 0.72), 74.0, false, false),
		_btn("title", "TITLE", "", Vector2(rx * 0.5 + 170.0, by * 0.72), 74.0, false, false),
	]
	_stick_base = Vector2(230.0, vp.y - 280.0)
	_stick_knob = _stick_base


func _btn(id: String, label: String, action: String, pos: Vector2, r: float, hold: bool, look: bool) -> Dictionary:
	return {"id": id, "label": label, "action": action, "pos": pos, "r": r, "hold": hold, "look": look, "finger": -1, "last": Vector2.ZERO}


func _shown(b: Dictionary) -> bool:
	var p := Game.player
	var over: bool = p != null and (p.dead or p.won)
	if b["id"] in ["rise", "title"]:
		return over
	return not over


func _process(_delta: float) -> void:
	var on := _active()
	if on != visible:
		visible = on
		if not on:
			_release_all()
	if Game.touch:
		# fingers are a mouse only while menus are up
		Input.emulate_mouse_from_touch = not on
	if on:
		_layout()
		# the pause button drops below the boss bar while one is up
		for b in _buttons:
			if b["id"] == "pause":
				b["pos"].y = 168.0 if Game.hud and Game.hud._boss_on else 46.0
		_ctrl.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not Game.touch:
		Game.touch = true
		if Game.player:
			Game.player._free_mouse = true
	if not visible:
		return
	if event is InputEventScreenTouch:
		_touch(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_drag(event)
		get_viewport().set_input_as_handled()


func _touch(e: InputEventScreenTouch) -> void:
	_layout()
	if e.pressed:
		for b in _buttons:
			if _shown(b) and b["finger"] == -1 and e.position.distance_to(b["pos"]) <= b["r"] * 1.15:
				b["finger"] = e.index
				b["last"] = e.position
				_press(b)
				return
		if e.position.x < _vp.x * 0.42 and e.position.y > _vp.y * 0.25 and _stick_finger == -1:
			_stick_finger = e.index
			_stick_base = Vector2(clampf(e.position.x, STICK_R + 20.0, _vp.x * 0.42 - STICK_R), clampf(e.position.y, _vp.y * 0.3, _vp.y - STICK_R - 20.0))
			_stick_knob = e.position
			_apply_stick()
			return
		if _look_finger == -1:
			_look_finger = e.index
			_look_last = e.position
		return
	# released
	for b in _buttons:
		if b["finger"] == e.index:
			b["finger"] = -1
			_release(b)
			return
	if e.index == _stick_finger:
		_stick_finger = -1
		_stick_knob = _stick_base
		_apply_stick()
	elif e.index == _look_finger:
		_look_finger = -1


func _drag(e: InputEventScreenDrag) -> void:
	if e.index == _stick_finger:
		_stick_knob = e.position
		_apply_stick()
		return
	if e.index == _look_finger:
		_look(e.position - _look_last)
		_look_last = e.position
		return
	for b in _buttons:
		if b["finger"] == e.index and b["look"]:
			_look(e.position - b["last"])
			b["last"] = e.position
			return


func _look(rel: Vector2) -> void:
	var p := Game.player
	if p and not p.dead:
		p.touch_look(rel * LOOK_SENS * (1600.0 / maxf(_vp.x, 1.0)) * 1.0)


func _apply_stick() -> void:
	var v := _stick_knob - _stick_base
	if v.length() > STICK_R:
		v = v.normalized() * STICK_R
		_stick_knob = _stick_base + v
	var s := v / STICK_R
	if s.length() < 0.14:
		s = Vector2.ZERO
	_axis("move_right", "move_left", s.x)
	_axis("move_back", "move_forward", s.y)


func _axis(pos_action: String, neg_action: String, val: float) -> void:
	if val > 0.0:
		Input.action_press(pos_action, minf(val * 1.2, 1.0))
		Input.action_release(neg_action)
	elif val < 0.0:
		Input.action_press(neg_action, minf(-val * 1.2, 1.0))
		Input.action_release(pos_action)
	else:
		Input.action_release(pos_action)
		Input.action_release(neg_action)


func _press(b: Dictionary) -> void:
	match b["id"]:
		"pause":
			if Game.menu:
				Game.menu._pause_game()
			return
		"rise":
			var ev := InputEventAction.new()
			ev.action = "restart"
			ev.pressed = true
			Input.parse_input_event(ev)
			return
		"title":
			if Game.menu:
				Game.menu._to_title()
			return
	Input.action_press(b["action"])
	if not b["hold"]:
		# taps: a real press this frame, released next frame so just_pressed fires once
		get_tree().create_timer(0.1, true, false, true).timeout.connect(func(): Input.action_release(b["action"]))


func _release(b: Dictionary) -> void:
	if b["hold"] and b["action"] != "":
		Input.action_release(b["action"])


func _release_all() -> void:
	for b in _buttons:
		if b["finger"] != -1:
			b["finger"] = -1
			_release(b)
	_stick_finger = -1
	_look_finger = -1
	_stick_knob = _stick_base
	for a in ["move_left", "move_right", "move_forward", "move_back", "shoot", "alt_fire"]:
		Input.action_release(a)


func _draw_controls() -> void:
	var font: Font = Game.hud.font_big if Game.hud else ThemeDB.fallback_font
	# move stick
	var p := Game.player
	if p and not (p.dead or p.won):
		var active := _stick_finger != -1
		_ctrl.draw_circle(_stick_base, STICK_R, Color(0.04, 0.025, 0.02, 0.4 if active else 0.3))
		_ctrl.draw_arc(_stick_base, STICK_R, 0.0, TAU, 48, Color(BONE, 0.45 if active else 0.25), 3.0, true)
		_ctrl.draw_circle(_stick_knob, 44.0, Color(0.55, 0.1, 0.05, 0.55) if active else Color(0.2, 0.12, 0.1, 0.45))
		_ctrl.draw_arc(_stick_knob, 44.0, 0.0, TAU, 32, Color(BONE, 0.6), 2.5, true)
		if not active:
			_center_text(font, _stick_base + Vector2(0, STICK_R + 26.0), "MOVE", 18, Color(BONE, 0.4))
	for b in _buttons:
		if not _shown(b):
			continue
		var down: bool = b["finger"] != -1
		var r: float = b["r"]
		var fill := Color(0.62, 0.1, 0.05, 0.7) if down else Color(0.04, 0.025, 0.02, 0.5)
		if b["id"] == "fire":
			fill = Color(0.78, 0.13, 0.05, 0.75) if down else Color(0.42, 0.06, 0.03, 0.55)
		_ctrl.draw_circle(b["pos"] + Vector2(0, 3), r, Color(0, 0, 0, 0.25))
		_ctrl.draw_circle(b["pos"], r, fill)
		_ctrl.draw_arc(b["pos"], r - 1.0, 0.0, TAU, 48, Color(BONE, 0.7 if down else 0.35), 2.0, true)
		var size := 30 if b["id"] == "fire" else (16 if r < 45.0 else 22)
		if b["id"] in ["rise", "title"]:
			size = 24
		_center_text(font, b["pos"], b["label"], size, Color(BONE, 0.95 if down else 0.8))


func _center_text(font: Font, at: Vector2, text: String, size: int, col: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_ctrl.draw_string(font, at + Vector2(-w * 0.5, size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
