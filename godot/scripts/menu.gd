class_name Menu
extends CanvasLayer
## Title screen, how-to-play page and pause screen. Keeps running while the tree is paused.
## The title flies a camera slowly around the ossuary hall behind the menu.

const RED := Color(0.86, 0.1, 0.06)
const BONE := Color(0.9, 0.82, 0.66)
const DIM := Color(0.62, 0.52, 0.44)

var state := "title"   # title | howto | play | paused
var _cam: Camera3D
var _t := 0.0
var _title: Control
var _howto: Control
var _pause: Control
var _pause_head: Label
var _pause_sub: Label
var _howto_from := "title"
var _grace := 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.menu = self
	_title = _build_title()
	_howto = _build_howto()
	_pause = _build_pause()
	if Game.skip_title:
		_show_ready(_verb() + " TO DESCEND", "Horde mode: survive the waves" if Game.mode == "horde" else "The Charnel Gate awaits")
	else:
		_enter_title()


# ---------------------------------------------------------------- flow
func _enter_title() -> void:
	state = "title"
	get_tree().paused = false
	_web_lock(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_game_visible(false)
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 70.0
		_cam.far = 400.0
		add_child(_cam)
	_cam.make_current()
	_title.visible = true
	_howto.visible = false
	_pause.visible = false


func _set_game_visible(on: bool) -> void:
	var p := Game.player
	if Game.hud:
		Game.hud.visible = on
	if p and p.weapons and p.weapons.vm_layer:
		p.weapons.vm_layer.visible = on


func _start(mode: String) -> void:
	if mode != Game.mode:
		Game.mode = mode
		Game.skip_title = true
		_reload()
		return
	Game.skip_title = true
	if Game.touch:
		_begin_play()
	elif OS.has_feature("web"):
		# pointer lock needs a click on the game itself, so take one more click to descend
		_show_ready(_verb() + " TO DESCEND", "The Charnel Gate awaits")
	else:
		_begin_play()


func _begin_play() -> void:
	_title.visible = false
	_howto.visible = false
	_pause.visible = false
	_set_game_visible(true)
	var p := Game.player
	p.camera.make_current()
	if state == "title" or state == "howto" or not get_meta("started", false):
		set_meta("started", true)
		Game.start_msec = Time.get_ticks_msec()
		if Game.touch:
			Game.hud.hint("Left thumb moves · drag the right side to look · hold FIRE and drag to aim", 8.0)
		else:
			Game.hud.hint("WASD move · SPACE jump (twice to double-jump) · SHIFT dash · E hook · F kick · LMB/RMB fire · 1-7 guns", 8.0)
	state = "play"
	get_tree().paused = false
	_engage()


## Capture the mouse. Browsers grant pointer lock from the click itself (see web/shell.html);
## inside embeds that refuse it, fall back to a free cursor so the game still plays.
func _engage() -> void:
	_grace = 1.3
	if Game.touch:
		Game.player._free_mouse = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	_web_lock(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if OS.has_feature("web"):
		get_tree().create_timer(1.0, true, false, true).timeout.connect(func():
			var p := Game.player
			if p and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and state == "play":
				p._free_mouse = true)


func _pause_game() -> void:
	state = "paused"
	get_tree().paused = true
	_web_lock(true)
	_pause_head.text = "PAUSED"
	_pause_sub.text = _verb().capitalize() + " anywhere to resume"
	_pause.visible = true


func _show_ready(head: String, sub: String) -> void:
	state = "paused"
	get_tree().paused = true
	_set_game_visible(true)
	Game.player.camera.make_current()
	_web_lock(true)
	_title.visible = false
	_howto.visible = false
	if Game.hud:
		Game.hud.visible = false
	_pause_head.text = head
	_pause_sub.text = sub
	_pause.visible = true


func _to_title() -> void:
	Game.skip_title = false
	_reload()


func _reload() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func _verb() -> String:
	return "TAP" if Game.touch else "CLICK"


func _web_lock(on: bool) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__gwLock = %s;" % ("true" if on else "false"))


func _process(delta: float) -> void:
	_t += delta
	if state in ["title", "howto"] and _cam:
		var c := Vector3(0, 3.0, 59)
		var a := _t * 0.07 + 0.6
		_cam.global_position = c + Vector3(sin(a) * 13.0, 2.5 + sin(_t * 0.23) * 1.2, cos(a) * 13.0)
		_cam.look_at(c + Vector3(0, 0.5, 0))
	var p := Game.player
	if state == "play" and p:
		_grace -= delta
		if _grace <= 0.0 and not p.engaged() and not p.dead and not p.won:
			_pause_game()


func _input(event: InputEvent) -> void:
	var p := Game.player
	if p == null:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T and (p.dead or p.won) and state == "play":
		_to_title()
		return
	if state == "paused" and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# clicks on the pause screen's own buttons are handled by those buttons
		var hovered := get_viewport().gui_get_hovered_control()
		if hovered is Button:
			return
		get_viewport().set_input_as_handled()
		_begin_play()


# ---------------------------------------------------------------- building
func _font(kind: String) -> Font:
	var h := Game.hud
	match kind:
		"title":
			return h.font_title
		"body":
			return h.font_body
		"num":
			return h.font_num
	return h.font_big


func _label(text: String, size: int, color: Color, kind := "big") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", maxi(4, size / 8))
	l.add_theme_color_override("font_shadow_color", Color(0.3, 0.0, 0.0, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, cb: Callable, size := 40) -> Button:
	var b := Button.new()
	b.text = "  " + text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", _font("title"))
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", BONE)
	b.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.85))
	b.add_theme_color_override("font_pressed_color", RED)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	b.add_theme_constant_override("outline_size", 6)
	var empty := StyleBoxEmpty.new()
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.55, 0.04, 0.02, 0.55)
	hover.border_color = Color(1.0, 0.25, 0.1)
	hover.border_width_left = 5
	hover.skew = Vector2(0.25, 0)
	for st in ["normal", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, empty)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.custom_minimum_size = Vector2(520, size + 22)
	b.mouse_entered.connect(func(): Game.snd2d("tick", -18.0, 0.8))
	b.pressed.connect(func():
		Game.snd2d("killtick", -10.0, 0.7)
		cb.call())
	return b


func _full(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _shade(width_frac: float) -> TextureRect:
	var tr := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, width_frac, minf(width_frac + 0.3, 1.0)])
	g.colors = PackedColorArray([Color(0.03, 0.0, 0.0, 0.92), Color(0.04, 0.0, 0.0, 0.78), Color(0, 0, 0, 0)])
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	tr.texture = gt
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _build_title() -> Control:
	var root := _full(Control.new())
	root.add_child(_shade(0.36))
	var box := VBoxContainer.new()
	box.position = Vector2(90, 86)
	box.add_theme_constant_override("separation", 4)
	root.add_child(box)
	box.add_child(_label("FLESHVOW", 124, RED, "title"))
	box.add_child(_label("Descend through the dead. Leave nothing in one piece.", 26, BONE, "body"))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	box.add_child(gap)
	for line in ["Seven brutal guns, each with an alt-fire", "Hordes of the dead that come apart limb from limb",
			"Five hellish zones and a three-headed boss", "Beat the clock, chase S-ranks and wave records"]:
		box.add_child(_label("✚  " + line, 22, DIM, "big"))
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 30)
	box.add_child(gap2)
	box.add_child(_button("DESCEND", _start.bind("campaign"), 46))
	box.add_child(_button("THE ENDLESS HORDE", _start.bind("horde"), 40))
	box.add_child(_button("HOW TO PLAY", func(): _show_howto("title"), 34))
	var rec := _label("", 20, DIM, "big")
	rec.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	rec.position = Vector2(96, -96)
	rec.size = Vector2(1000, 60)
	var cs: int = Game.load_best("campaign_score", 0)
	var ct: int = Game.load_best("campaign_time", 0)
	var cr: String = Game.load_best("campaign_rank", "—")
	var hw: int = Game.load_best("horde_wave", 0)
	var hs: int = Game.load_best("horde_score", 0)
	var t1 := "Campaign best:  rank %s  ·  %s  ·  %d:%02d" % [cr, Hud.commas(cs), ct / 60, ct % 60] if cs > 0 else "Campaign best:  not yet survived"
	var t2 := "Horde best:  wave %d  ·  %s" % [hw, Hud.commas(hs)] if hs > 0 else "Horde best:  not yet attempted"
	rec.text = t1 + "\n" + t2
	root.add_child(rec)
	var foot := _label("Tap a choice to begin. Turn your device sideways; the pause button is at the top." if Game.touch else "Click a choice to begin. The mouse is captured in play; Esc pauses.", 18, Color(0.5, 0.42, 0.36), "body")
	foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	foot.position = Vector2(96, -34)
	root.add_child(foot)
	return root


func _build_howto() -> Control:
	var root := _full(ColorRect.new())
	(root as ColorRect).color = Color(0.03, 0.0, 0.0, 0.9)
	root.visible = false
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var title := _label("HOW TO PLAY", 72, RED, "title")
	title.position = Vector2(90, 50)
	root.add_child(title)
	var cols := HBoxContainer.new()
	cols.position = Vector2(96, 160)
	cols.add_theme_constant_override("separation", 80)
	root.add_child(cols)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	cols.add_child(left)
	left.add_child(_label("CONTROLS", 30, BONE, "title"))
	for row in [["WASD", "Move"], ["Mouse", "Look"], ["Left click", "Fire"], ["Right click", "Alt-fire (every gun has one)"],
			["Space", "Jump · press again mid-air to double-jump"], ["Shift", "Dash (2 charges, refill fast)"],
			["E / Middle click", "Meat hook: fly to walls, yank enemies"], ["F", "Kick"], ["1-7 / wheel", "Weapons"], ["Q", "Last weapon"],
			["Esc", "Pause"], ["R", "Respawn / restart"]]:
		var h := HBoxContainer.new()
		var k := _label(row[0], 22, Color(1.0, 0.75, 0.35), "big")
		k.custom_minimum_size = Vector2(190, 0)
		h.add_child(k)
		h.add_child(_label(row[1], 22, BONE, "big"))
		left.add_child(h)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.custom_minimum_size = Vector2(700, 0)
	cols.add_child(right)
	right.add_child(_label("HOW TO SURVIVE", 30, BONE, "title"))
	for tip in [
			"Be aggressive. Every kill bleeds glowing blood motes that fly to you and heal you.",
			"Heads and limbs are worth extra. A fast, deathless run earns the best rank.",
			"Take them apart. Shoot off legs and they crawl; take the head and they run blind. Explosives tear bodies apart.",
			"Corpses are not safe. Necromancers raise the dead: kill them first, and blast the bodies so nothing gets back up.",
			"Use the alt-fires: the bone-slug pierces lines, stakes pin corpses to walls, the nova clears a crowd.",
			"Launch pads hurl you upward. Chain dash, double-jump and the hook to stay out of reach.",
			"The radar (bottom left, top left on touch screens) shows the dead around you. Red dots above or below have an arrow.",
			"A burning skull grants GORE FRENZY: triple damage for a short while.",
			"The boss: sever all three heads before they regrow, then destroy the heart.",
			"Campaign: finish fast, kill everything, and die little for an S rank. Horde: survive as many waves as you can."]:
		var l := _label("✚  " + tip, 21, DIM, "big")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(700, 0)
		right.add_child(l)

	var back := _button("BACK", func():
		if _howto_from == "title":
			_title.visible = true
			state = "title"
		_howto.visible = false, 34)
	back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	back.position = Vector2(80, -100)
	root.add_child(back)
	return root


func _show_howto(from: String) -> void:
	_howto_from = from
	state = "howto"
	_title.visible = false
	_howto.visible = true


func _build_pause() -> Control:
	var root := _full(ColorRect.new())
	(root as ColorRect).color = Color(0.03, 0.0, 0.0, 0.86)
	root.visible = false
	_pause_head = _label("PAUSED", 96, RED, "title")
	_pause_head.set_anchors_preset(Control.PRESET_CENTER)
	_pause_head.position = Vector2(-700, -230)
	_pause_head.size = Vector2(1400, 110)
	_pause_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_pause_head)
	_pause_sub = _label("Click anywhere to resume", 30, BONE, "body")
	_pause_sub.set_anchors_preset(Control.PRESET_CENTER)
	_pause_sub.position = Vector2(-700, -112)
	_pause_sub.size = Vector2(1400, 40)
	_pause_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_pause_sub)
	var ctl := _label(("Left thumb: move  ·  drag the right side: look  ·  hold FIRE and drag to aim
ALT alt-fire  ·  JUMP twice to double-jump  ·  DASH  ·  HOOK  ·  KICK  ·  GUN next weapon") if Game.touch else "WASD move  ·  Space jump / double-jump  ·  Shift dash  ·  E hook  ·  F kick\nLMB fire  ·  RMB alt-fire  ·  1-7 weapons  ·  Q last weapon  ·  Esc pause",
			22, DIM, "big")
	ctl.set_anchors_preset(Control.PRESET_CENTER)
	ctl.position = Vector2(-700, -50)
	ctl.size = Vector2(1400, 70)
	ctl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(ctl)
	var quit := _button("QUIT TO TITLE", _to_title, 30)
	quit.set_anchors_preset(Control.PRESET_CENTER)
	quit.custom_minimum_size = Vector2(340, 52)
	quit.position = Vector2(-170, 80)
	root.add_child(quit)
	return root
