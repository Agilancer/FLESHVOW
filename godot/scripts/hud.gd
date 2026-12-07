class_name Hud
extends CanvasLayer
## Grim HUD. Nearly everything is drawn by hand in one pass so it can animate freely:
## slanted flesh/bone panels with ghosting bars, ammo gauge, weapon rack, a crosshair that
## blooms when you fire, a real drawn hitmarker, hurt wedges, a combo meter and a segmented
## boss bar. Text uses the bundled IM Fell font so it looks the same in the browser.

const FONT_PATH := "res://assets/fonts/im_fell_english.woff"
const RED := Color(0.88, 0.1, 0.06)
const HOT := Color(1.0, 0.32, 0.12)
const BONE := Color(0.9, 0.82, 0.66)
const DIM := Color(0.6, 0.48, 0.4)
const AMBER := Color(0.98, 0.72, 0.3)
const PANEL := Color(0.05, 0.015, 0.015, 0.74)
const INK := Color(0, 0, 0, 0.85)

var font_big: Font
var font_body: Font
var font_title: Font
var font_num: Font

var _canvas: Control
var _feed: VBoxContainer
var _callout: Label
var _title: Label
var _sub: Label
var _hint: Label
var _hurt: ColorRect
var _vignette: TextureRect
var _splatter: Control
var _dead: Control
var _victory: Control
var _victory_text: Label
var _co_tw: Tween

# drawn state
var _hp := 100.0
var _hp_ghost := 100.0
var _hp_flash := 0.0
var _armor := 0.0
var _armor_ghost := 0.0
var _weapon := ""
var _weapon_flash := 0.0
var _ammo := 0
var _ammo_max := 1
var _ammo_kind := ""
var _ammo_flash := 0.0
var _owned := {}
var _current := ""
var _spread := 0.0
var _hm_t := 0.0
var _hm_kill := false
var _hm_rot := 0.0
var _wedges: Array = []
var _boss_on := false
var _boss_name := ""
var _boss_frac := 1.0
var _boss_ghost := 1.0
var _boss_heads := ""
var _boss_flash := 0.0
var _combo_n := 0
var _combo_t := 0.0
var _combo_win := 1.0
var _combo_label := ""
var _combo_pop := 0.0
var _frenzy_t := 0.0
var _kills_pop := 0.0
var _score_shown := 0.0
var _score_pop := 0.0
var _pops: Array = []
var _wave := 0
var _wave_left := 0
var _wave_break := false
var _wave_break_t := 0.0
const RADAR_RANGE := 42.0


func _ready() -> void:
	layer = 2
	var base: Font = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else ThemeDB.fallback_font
	var big := FontVariation.new()
	big.base_font = base
	big.variation_embolden = 0.55
	font_big = big
	var body := FontVariation.new()
	body.base_font = base
	body.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.2, 1.0), Vector2.ZERO)
	font_body = body
	var ttl := FontVariation.new()
	ttl.base_font = base
	ttl.variation_embolden = 0.9
	ttl.spacing_glyph = 4
	font_title = ttl
	# IM Fell only has old-style figures (1 reads as I, 0 as o): counters use a slanted bold sans
	var num := FontVariation.new()
	num.base_font = ThemeDB.fallback_font
	num.variation_embolden = 0.9
	num.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(-0.14, 1.0), Vector2.ZERO)
	font_num = num

	_vignette = TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 1.0)
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 1))
	g.add_point(0.55, Color(0, 0, 0, 0.05))
	gt.gradient = g
	_vignette.texture = gt
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.modulate = Color(0.0, 0.0, 0.0, 0.85)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vignette)

	_splatter = Control.new()
	_splatter.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splatter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_splatter)

	_hurt = ColorRect.new()
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.color = Color(0.6, 0.0, 0.0, 0.0)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hurt)

	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)

	_feed = VBoxContainer.new()
	_feed.position = Vector2(28, 22)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed)

	_callout = _label("", 46, Color(1, 0.1, 0.05), font_title)
	_callout.set_anchors_preset(Control.PRESET_CENTER)
	_callout.position = Vector2(-500, 56)
	_callout.size = Vector2(1000, 60)
	_callout.pivot_offset = Vector2(500, 30)
	_callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_callout.modulate.a = 0.0
	add_child(_callout)

	_title = _label("", 78, Color(0.82, 0.08, 0.05), font_title)
	_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title.position = Vector2(-800, 168)
	_title.size = Vector2(1600, 96)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.modulate.a = 0.0
	add_child(_title)
	_sub = _label("", 28, Color(0.85, 0.76, 0.62), font_body)
	_sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_sub.position = Vector2(-800, 262)
	_sub.size = Vector2(1600, 40)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# a heavy dark outline and shadow so the subtitle reads over busy walls
	_sub.add_theme_constant_override("outline_size", 12)
	_sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_sub.add_theme_constant_override("shadow_outline_size", 16)
	_sub.modulate.a = 0.0
	add_child(_sub)
	_hint = _label("", 22, Color(0.8, 0.72, 0.6), font_body)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(-700, -214)
	_hint.size = Vector2(1400, 30)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.modulate.a = 0.0
	add_child(_hint)

	_dead = _screen("YOU ARE CARRION", "The crows have opinions about your remains.\n\nPress R to crawl back out of the dark")
	_victory = _screen("THE FLESHVOW IS BROKEN", "")
	_victory_text = _victory.get_child(2)


func _label(text: String, size: int, color: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", maxi(5, size / 7))
	l.add_theme_color_override("font_shadow_color", Color(0.25, 0.0, 0.0, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _screen(title: String, body: String) -> Control:
	var root := ColorRect.new()
	root.color = Color(0.12, 0.0, 0.0, 0.8)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var t := _label(title, 104, Color(0.88, 0.06, 0.04), font_title)
	t.set_anchors_preset(Control.PRESET_CENTER)
	t.position = Vector2(-900, -210)
	t.size = Vector2(1800, 120)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(t)
	var line := ColorRect.new()
	line.color = Color(0.7, 0.05, 0.03, 0.8)
	line.set_anchors_preset(Control.PRESET_CENTER)
	line.position = Vector2(-360, -82)
	line.size = Vector2(720, 3)
	root.add_child(line)
	var b := _label(body, 28, Color(0.88, 0.78, 0.64), font_body)
	b.set_anchors_preset(Control.PRESET_CENTER)
	b.position = Vector2(-800, -56)
	b.size = Vector2(1600, 320)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(b)
	return root


func _process(delta: float) -> void:
	var p := Game.player
	if p == null:
		return
	var low := clampf(1.0 - p.hp / 40.0, 0.0, 1.0) if not p.dead else 0.0
	var pulse := (sin(Time.get_ticks_msec() / 160.0) * 0.5 + 0.5) * low
	_vignette.modulate = Color(0.25 * low, 0.0, 0.0, 0.85).lerp(Color(0.5, 0.0, 0.0, 1.0), pulse * 0.6)
	if p.frenzy > 0.0:
		_vignette.modulate = Color(0.6, 0.02, 0.0, 0.9)
	_hurt.color.a = move_toward(_hurt.color.a, 0.0, delta * 1.2)
	for c in _splatter.get_children():
		c.modulate.a -= delta * 0.25
		if c.modulate.a <= 0.0:
			c.queue_free()
	# animate drawn state
	_hp_ghost = _hp if _hp > _hp_ghost else move_toward(_hp_ghost, _hp, delta * (25.0 + (_hp_ghost - _hp) * 2.0))
	_armor_ghost = _armor if _armor > _armor_ghost else move_toward(_armor_ghost, _armor, delta * 40.0)
	_boss_ghost = _boss_frac if _boss_frac > _boss_ghost else move_toward(_boss_ghost, _boss_frac, delta * 0.12)
	_hp_flash = maxf(_hp_flash - delta * 3.0, 0.0)
	_weapon_flash = maxf(_weapon_flash - delta * 2.5, 0.0)
	_ammo_flash = maxf(_ammo_flash - delta * 6.0, 0.0)
	_boss_flash = maxf(_boss_flash - delta * 5.0, 0.0)
	_spread = move_toward(_spread, 0.0, delta * (2.5 + _spread * 6.0))
	_hm_t = maxf(_hm_t - delta / (0.5 if _hm_kill else 0.28), 0.0)
	_combo_pop = maxf(_combo_pop - delta * 4.0, 0.0)
	_kills_pop = maxf(_kills_pop - delta * 3.0, 0.0)
	_score_pop = maxf(_score_pop - delta * 3.0, 0.0)
	_score_shown = move_toward(_score_shown, Game.score, maxf(absf(Game.score - _score_shown) * delta * 8.0, 40.0 * delta))
	for pp in _pops:
		pp[1] -= delta * 1.1
	_pops = _pops.filter(func(pp): return pp[1] > 0.0)
	if _combo_t > 0.0:
		_combo_t = maxf(_combo_t - delta, 0.0)
		if _combo_t <= 0.0:
			_combo_n = 0
	for w in _wedges:
		w[1] -= delta * 1.4
	_wedges = _wedges.filter(func(w): return w[1] > 0.0)
	_frenzy_t = p.frenzy
	_canvas.queue_redraw()


# ---------------------------------------------------------------- drawing
func _para(x: float, y: float, w: float, h: float, slant: float, c: Color) -> void:
	_canvas.draw_colored_polygon(PackedVector2Array([Vector2(x + slant, y), Vector2(x + w + slant, y), Vector2(x + w, y + h), Vector2(x, y + h)]), c)


func _para_line(x: float, y: float, w: float, h: float, slant: float, c: Color, width := 1.5) -> void:
	var pts := PackedVector2Array([Vector2(x + slant, y), Vector2(x + w + slant, y), Vector2(x + w, y + h), Vector2(x, y + h), Vector2(x + slant, y)])
	_canvas.draw_polyline(pts, c, width, true)


func _txt(pos: Vector2, text: String, size: int, c: Color, f: Font = null, align := 0) -> void:
	if f == null:
		f = font_big
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := pos.x - (w if align == 2 else (w * 0.5 if align == 1 else 0.0))
	var at := Vector2(x, pos.y)
	_canvas.draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(4, size / 7), INK)
	_canvas.draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


## Slanted bar made of segments; ghost shows recent loss.
func _bar(x: float, y: float, w: float, h: float, frac: float, ghost: float, c: Color, segs: int) -> void:
	var slant := h * 0.6
	_para(x - 2, y - 2, w + 4, h + 4, slant, Color(0, 0, 0, 0.65))
	_para(x, y, w, h, slant, Color(c.r * 0.18, c.g * 0.12, c.b * 0.12, 0.85))
	ghost = clampf(ghost, 0.0, 1.0)
	frac = clampf(frac, 0.0, 1.0)
	if ghost > frac:
		_para(x + w * frac, y, w * (ghost - frac), h, slant, Color(1.0, 0.85, 0.7, 0.55))
	if frac > 0.0:
		_para(x, y, w * frac, h, slant, c)
		_para(x, y, w * frac, h * 0.35, slant * 0.35, Color(1, 1, 1, 0.16))
	for i in range(1, segs):
		var sx := x + w * i / float(segs)
		_canvas.draw_line(Vector2(sx + slant, y), Vector2(sx, y + h), Color(0, 0, 0, 0.55), 2.0)


func _draw_hud() -> void:
	var vp := _canvas.size
	var p := Game.player
	if p == null:
		return
	var t := Time.get_ticks_msec() / 1000.0
	var cx := vp.x * 0.5
	var cy := vp.y * 0.5
	var show_hud := not p.dead and not _victory.visible

	if show_hud:
		_draw_vitals(vp, t)
		_draw_arms(vp, t)
		_draw_crosshair(Vector2(cx, cy))
	_draw_kills(vp)
	_draw_wedges(Vector2(cx, cy))
	if _boss_on:
		_draw_boss(vp, t)
	if _combo_n >= 2 and _combo_t > 0.0:
		pass
	if show_hud:
		_draw_radar(vp, t)
	if _wave > 0:
		var wt := ("NEXT WAVE IN %d" % ceili(_wave_break_t)) if _wave_break else ("WAVE %d   ·   %d LEFT" % [_wave, _wave_left])
		_txt(Vector2(cx, 42 if not _boss_on else 118), wt, 26, BONE if not _wave_break else HOT, font_num, 1)
	if _frenzy_t > 0.0:
		var a := 0.75 + 0.25 * sin(t * 12.0)
		_txt(Vector2(cx, 150 if not _boss_on else 132), "GORE FRENZY", 34, Color(1.0, 0.15, 0.05, a), font_title, 1)
		var fw := 220.0 * clampf(_frenzy_t / 12.0, 0.0, 1.0)
		_para(cx - 110, 160 if not _boss_on else 142, fw, 5, 3, Color(1.0, 0.2, 0.05, a))


func _draw_vitals(vp: Vector2, t: float) -> void:
	var x := 26.0
	var y := vp.y - 136.0
	_para(x, y, 440, 110, 22, PANEL)
	_canvas.draw_line(Vector2(x + 22, y), Vector2(x + 462, y), Color(0.7, 0.06, 0.03, 0.9), 2.0)
	_canvas.draw_line(Vector2(x, y + 110), Vector2(x + 300, y + 110), Color(0.7, 0.06, 0.03, 0.5), 1.0)
	# flesh
	var low := _hp < 30.0
	var hc := RED
	if _hp > 100.0:
		hc = HOT
	if low:
		hc = RED.lerp(Color(1, 0.8, 0.7), 0.5 + 0.5 * sin(t * 14.0))
	hc = hc.lerp(Color.WHITE, _hp_flash * 0.6)
	_txt(Vector2(x + 30, y + 26), "FLESH", 17, DIM)
	_txt(Vector2(x + 26, y + 88), str(maxi(int(ceil(_hp)), 0)), 58, hc, font_num)
	_bar(x + 152, y + 16, 270, 18, minf(_hp, 100.0) / 100.0, minf(_hp_ghost, 100.0) / 100.0, hc, 10)
	if _hp > 100.0 or _hp_ghost > 100.0:
		_bar(x + 152, y + 38, 270, 5, (_hp - 100.0) / 100.0, (_hp_ghost - 100.0) / 100.0, HOT, 10)
	# bone
	_txt(Vector2(x + 154, y + 66), "BONE", 17, DIM)
	_txt(Vector2(x + 210, y + 70), str(int(_armor)), 28, BONE, font_num)
	_bar(x + 268, y + 54, 154, 11, _armor / 200.0, _armor_ghost / 200.0, BONE, 8)
	# dash pips (fill while recharging)
	var dash: float = p_dash()
	_txt(Vector2(x + 154, y + 96), "DASH", 15, DIM)
	for i in 2:
		var px := x + 212 + i * 52
		var f := clampf(dash - i, 0.0, 1.0)
		_para(px, y + 84, 44, 10, 5, Color(0.1, 0.05, 0.03, 0.9))
		var c := AMBER if f >= 1.0 else Color(0.55, 0.32, 0.12)
		if f > 0.0:
			_para(px, y + 84, 44 * f, 10, 5, c)
		_para_line(px, y + 84, 44, 10, 5, Color(0, 0, 0, 0.7), 1.0)


func p_dash() -> float:
	var p := Game.player
	return p._dash_charges if p else 0.0


func _draw_arms(vp: Vector2, t: float) -> void:
	var x := vp.x - 466.0
	var y := vp.y - 136.0
	_para(x, y, 440, 110, -22, PANEL)
	_canvas.draw_line(Vector2(x - 22, y), Vector2(x + 418, y), Color(0.7, 0.06, 0.03, 0.9), 2.0)
	var right := vp.x - 48.0
	var wc := BONE.lerp(HOT, _weapon_flash)
	_txt(Vector2(right, y + 28), _weapon, 24, wc, font_big, 2)
	var frac := float(_ammo) / maxf(_ammo_max, 1)
	var ac := AMBER
	if frac < 0.15:
		ac = AMBER.lerp(RED, 0.5 + 0.5 * sin(t * 10.0))
	ac = ac.lerp(Color.WHITE, _ammo_flash * 0.5)
	_txt(Vector2(right, y + 94), str(_ammo), 58, ac, font_num, 2)
	_txt(Vector2(x + 14, y + 58), _ammo_kind, 18, DIM)
	_bar(x + 10, y + 70, 200, 9, frac, frac, ac, 10)
	# weapon rack
	var sx := vp.x - 30.0 - 7 * 40.0
	for i in 7:
		var id: String = WeaponSystem.ORDER[i]
		var bx := sx + i * 40.0
		var by := y - 34.0
		var have := _owned.has(id)
		var cur := id == _current
		if cur:
			by -= 5.0
			_para(bx - 2, by - 2, 38, 30, 6, Color(1.0, 0.25, 0.05, 0.35))
			_para(bx, by, 34, 26, 6, Color(0.7, 0.07, 0.03, 0.95))
		else:
			_para(bx, by, 34, 26, 6, Color(0.05, 0.02, 0.02, 0.7 if have else 0.35))
		_para_line(bx, by, 34, 26, 6, BONE if have else Color(0.4, 0.33, 0.3, 0.35), 1.5 if have else 1.0)
		var tc := Color.WHITE if cur else (BONE if have else Color(0.45, 0.38, 0.34, 0.45))
		_txt(Vector2(bx + 20, by + 21), str(i + 1), 17, tc, font_num, 1)


func _draw_kills(vp: Vector2) -> void:
	var right := vp.x - 30.0
	var s := 30 + int(_kills_pop * 12.0)
	var c := BONE.lerp(HOT, _kills_pop)
	var tot := "/ %d" % Game.total_enemies if Game.total_enemies > 0 else ""
	var tw := font_num.get_string_size(tot, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_txt(Vector2(right, 56), tot, 18, DIM, font_num, 2)
	_txt(Vector2(right - tw - 8, 58), str(Game.kills), s, c, font_num, 2)
	_txt(Vector2(right, 82), "SLAIN", 16, DIM, font_big, 2)
	_canvas.draw_line(Vector2(right - 150, 88), Vector2(right, 88), Color(0.7, 0.06, 0.03, 0.7), 2.0)


func _draw_crosshair(c: Vector2) -> void:
	var gap := 5.0 + _spread * 26.0
	var ln := 7.0 + _spread * 4.0
	var col := Color(0.95, 0.9, 0.82, 0.9)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_canvas.draw_line(c + d * gap, c + d * (gap + ln), INK, 4.0)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_canvas.draw_line(c + d * gap, c + d * (gap + ln), col, 2.0)
	_canvas.draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), INK)
	_canvas.draw_rect(Rect2(c - Vector2(1, 1), Vector2(2, 2)), col)
	if _hm_t > 0.0:
		var k := _hm_t
		var e := 1.0 - k
		var inner := (9.0 + e * 7.0) if _hm_kill else (7.0 + e * 4.0)
		var outer := inner + (15.0 if _hm_kill else 9.0)
		var w := 3.5 if _hm_kill else 2.5
		var hc := Color(1.0, 0.12, 0.05, k) if _hm_kill else Color(1.0, 0.97, 0.9, k)
		for i in 4:
			var d := Vector2.from_angle(PI * 0.25 + i * PI * 0.5 + _hm_rot)
			_canvas.draw_line(c + d * inner, c + d * outer, Color(0, 0, 0, 0.85 * k), w + 2.5, true)
		for i in 4:
			var d := Vector2.from_angle(PI * 0.25 + i * PI * 0.5 + _hm_rot)
			_canvas.draw_line(c + d * inner, c + d * outer, hc, w, true)
		if _hm_kill:
			_canvas.draw_arc(c, outer + 5.0 + e * 10.0, 0.0, TAU, 40, Color(1.0, 0.1, 0.05, k * 0.6), 2.0, true)


func _draw_wedges(c: Vector2) -> void:
	for wv in _wedges:
		var a: float = wv[0] - PI * 0.5
		var life: float = clampf(wv[1], 0.0, 1.0)
		var pts := PackedVector2Array()
		var r0 := 120.0
		var r1 := 152.0
		for i in 9:
			pts.append(c + Vector2.from_angle(a - 0.32 + 0.64 * i / 8.0) * r1)
		for i in 9:
			pts.append(c + Vector2.from_angle(a + 0.32 - 0.64 * i / 8.0) * (r0 + absf(i - 4) * 3.0))
		_canvas.draw_colored_polygon(pts, Color(1.0, 0.08, 0.03, 0.75 * life))
		pts.append(pts[0])
		_canvas.draw_polyline(pts, Color(0, 0, 0, 0.6 * life), 2.0, true)


func _draw_boss(vp: Vector2, t: float) -> void:
	var w := 780.0
	var x := vp.x * 0.5 - w * 0.5
	var y := 52.0
	_txt(Vector2(vp.x * 0.5, y - 12), _boss_name, 30, RED.lerp(Color.WHITE, _boss_flash * 0.5), font_title, 1)
	var nw := font_title.get_string_size(_boss_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	_canvas.draw_line(Vector2(x + 10, y - 22), Vector2(vp.x * 0.5 - nw * 0.5 - 18, y - 22), Color(0.7, 0.06, 0.03, 0.8), 2.0)
	_canvas.draw_line(Vector2(vp.x * 0.5 + nw * 0.5 + 18, y - 22), Vector2(x + w - 10, y - 22), Color(0.7, 0.06, 0.03, 0.8), 2.0)
	var bc := Color(0.75, 0.05, 0.03).lerp(Color(1, 0.7, 0.6), _boss_flash)
	_bar(x, y, w, 20, _boss_frac, _boss_ghost, bc, 12)
	_para_line(x - 3, y - 3, w + 6, 26, 12, Color(0.7, 0.06, 0.03, 0.7 + 0.3 * sin(t * 3.0)), 1.5)
	if _boss_heads != "":
		_txt(Vector2(vp.x * 0.5, y + 50), _boss_heads, 20, BONE, font_body, 1)


func _draw_radar(vp: Vector2, t: float) -> void:
	var p := Game.player
	var r := 76.0
	var c := Vector2(30.0 + r, vp.y - 178.0 - r)
	if Game.touch:
		c = Vector2(30.0 + r, 96.0 + r)  # the left thumb lives down there on touch screens
	_canvas.draw_circle(c, r + 4.0, Color(0, 0, 0, 0.65))
	_canvas.draw_circle(c, r, Color(0.09, 0.012, 0.01, 0.72))
	_canvas.draw_arc(c, r * 0.5, 0.0, TAU, 40, Color(0.8, 0.08, 0.04, 0.25), 1.0, true)
	_canvas.draw_arc(c, r, 0.0, TAU, 64, Color(0.8, 0.08, 0.04, 0.8), 2.0, true)
	_canvas.draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), Color(0.8, 0.08, 0.04, 0.15), 1.0)
	_canvas.draw_line(c + Vector2(0, -r), c + Vector2(0, r), Color(0.8, 0.08, 0.04, 0.15), 1.0)
	# sweep
	var sweep := fmod(t * 2.4, TAU)
	var pts := PackedVector2Array([c])
	var cols := PackedColorArray([Color(1.0, 0.15, 0.05, 0.3)])
	for k in 13:
		pts.append(c + Vector2.from_angle(sweep - k * 0.07) * r)
		cols.append(Color(1.0, 0.15, 0.05, 0.3 * (1.0 - k / 12.0)))
	_canvas.draw_polygon(pts, cols)
	var basis_inv := p.global_basis.orthonormalized().inverse()
	var near := 0
	var list: Array = get_tree().get_nodes_in_group("enemies")
	var boss: Node3D = Game.level.get("boss") if Game.level else null
	if boss and is_instance_valid(boss) and _boss_on:
		list.append(boss)
	for e in list:
		if not (e is Node3D) or not is_instance_valid(e):
			continue
		var d: Vector3 = (e as Node3D).global_position - p.global_position
		var flat := Vector2(d.x, d.z).length()
		if flat > RADAR_RANGE * 1.6:
			continue
		var l := basis_inv * d
		var v := Vector2(l.x, l.z) / RADAR_RANGE * r
		var edge := v.length() > r - 4.0
		if edge:
			v = v.normalized() * (r - 4.0)
		else:
			near += 1
		var ang := atan2(v.y, v.x)
		var diff := fposmod(sweep - ang, TAU)
		var ping := clampf(1.0 - diff / 1.6, 0.0, 1.0)
		var big: bool = e == boss or (e.get("height") != null and float(e.get("height")) > 2.6)
		var col := Color(1.0, 0.2 + ping * 0.5, 0.1 + ping * 0.3, (0.45 if edge else 0.75) + ping * 0.25)
		var at := c + v
		var sz := (5.5 if big else 3.2) + ping * 1.5
		if e == boss:
			col = Color(1.0, 0.85, 0.3)
		if d.y > 3.0:
			_canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -sz - 1), at + Vector2(sz, sz * 0.7), at + Vector2(-sz, sz * 0.7)]), col)
		elif d.y < -3.0:
			_canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, sz + 1), at + Vector2(sz, -sz * 0.7), at + Vector2(-sz, -sz * 0.7)]), col)
		else:
			_canvas.draw_circle(at, sz, col)
	# you
	_canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(6, 6), c + Vector2(0, 3), c + Vector2(-6, 6)]), BONE)
	_txt(c + Vector2(0, r + 22), "%d NEAR" % near if near > 0 else "CLEAR", 16, HOT if near > 0 else DIM, font_num, 1)


func _draw_score(vp: Vector2, center: Vector2) -> void:
	var right := vp.x - 30.0
	_txt(Vector2(right, 124), commas(int(_score_shown)), 24, AMBER.darkened(0.15), font_num, 2)
	_txt(Vector2(right, 144), "SCORE", 14, DIM, font_big, 2)


static func commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


func _draw_combo(vp: Vector2) -> void:
	var right := vp.x - 40.0
	var y := vp.y * 0.42
	var s := 52 + int(_combo_pop * 26.0)
	var c := HOT.lerp(Color.WHITE, _combo_pop * 0.7)
	_txt(Vector2(right, y), "x%d" % _combo_n, s, c, font_num, 2)
	_txt(Vector2(right, y + 32), _combo_label, 22, BONE.lerp(HOT, _combo_pop), font_title, 2)
	var f := clampf(_combo_t / _combo_win, 0.0, 1.0)
	_para(right - 190, y + 44, 190, 6, -4, Color(0, 0, 0, 0.6))
	_para(right - 190 * f, y + 44, 190 * f, 6, -4, c)


# ---------------------------------------------------------------- api
func update_health(hp: float, armor: float) -> void:
	if absf(hp - _hp) > 0.5:
		_hp_flash = 1.0
	_hp = hp
	_armor = armor


func update_weapon(name: String, ammo_name: String, count: int, owned: Dictionary, current: String) -> void:
	if name != _weapon:
		_weapon_flash = 1.0
	if count > _ammo:
		_ammo_flash = 1.0
	_weapon = name
	_ammo = count
	_ammo_kind = ammo_name
	_owned = owned
	_current = current
	if WeaponSystem.DEFS.has(current):
		_ammo_max = WeaponSystem.AMMO_MAX[WeaponSystem.DEFS[current]["ammo"]]


func set_dash(_charges: float) -> void:
	pass


func update_kills() -> void:
	_kills_pop = 1.0


func score_pop(_points: int) -> void:
	pass


func set_wave(wave: int, left: int, breaking: bool, break_t: float) -> void:
	_wave = wave
	_wave_left = left
	_wave_break = breaking
	_wave_break_t = break_t


func death_text(head: String, body: String) -> void:
	(_dead.get_child(0) as Label).text = head
	(_dead.get_child(2) as Label).text = body


func set_frenzy(t: float) -> void:
	_frenzy_t = t


## Crosshair bloom when firing.
func shot_fired(amount: float) -> void:
	_spread = minf(_spread + 0.25 + amount * 6.0, 1.6)


func combo(n: int, label: String, window: float) -> void:
	_combo_n = n
	_combo_label = label
	_combo_t = window
	_combo_win = window
	_combo_pop = 1.0


func feed(text: String, color: Color, dur: float) -> void:
	var l := _label(text, 22, color, font_big)
	_feed.add_child(l)
	if _feed.get_child_count() > 6:
		_feed.get_child(0).queue_free()
	l.modulate.a = 0.0
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.15)
	tw.tween_interval(dur)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)


func callout(text: String, color := Color(0.9, 0.1, 0.05)) -> void:
	_callout.text = text
	var vw := get_viewport().get_visible_rect().size.x
	var fs := 46
	while fs > 20 and font_title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > vw - 140.0:
		fs -= 2
	_callout.add_theme_font_size_override("font_size", fs)
	_callout.offset_left = -(vw - 60.0) * 0.5
	_callout.offset_right = (vw - 60.0) * 0.5
	_callout.pivot_offset = Vector2(_callout.size.x * 0.5, 30)
	_callout.add_theme_color_override("font_color", color)
	_callout.modulate.a = 1.0
	_callout.scale = Vector2.ONE * 1.5
	if _co_tw:
		_co_tw.kill()
	_co_tw = create_tween()
	_co_tw.tween_property(_callout, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_co_tw.tween_interval(0.8)
	_co_tw.tween_property(_callout, "modulate:a", 0.0, 0.6)


func title(t: String, sub: String) -> void:
	_title.text = t
	_sub.text = sub
	var tw := create_tween()
	_title.modulate.a = 0.0
	_sub.modulate.a = 0.0
	tw.tween_property(_title, "modulate:a", 1.0, 1.0)
	tw.parallel().tween_property(_sub, "modulate:a", 1.0, 1.6)
	tw.tween_interval(3.0)
	tw.tween_property(_title, "modulate:a", 0.0, 1.5)
	tw.parallel().tween_property(_sub, "modulate:a", 0.0, 1.5)


func hint(text: String, dur := 5.0) -> void:
	_hint.text = text
	var tw := create_tween()
	_hint.modulate.a = 0.0
	tw.tween_property(_hint, "modulate:a", 1.0, 0.5)
	tw.tween_interval(dur)
	tw.tween_property(_hint, "modulate:a", 0.0, 1.0)


func hitmarker(kill: bool) -> void:
	# a kill always wins over a plain hit landing in the same frame
	if _hm_kill and _hm_t > 0.6 and not kill:
		return
	_hm_kill = kill
	_hm_t = 1.0
	_hm_rot = randf_range(-0.08, 0.08)
	Game.snd2d("killtick" if kill else "tick", -8.0 if kill else -16.0, 1.0, 0.08)


func hurt(amount: float, angle: float) -> void:
	_hurt.color.a = clampf(_hurt.color.a + amount / 60.0, 0.0, 0.55)
	if angle != INF:
		_wedges.append([angle, 1.0])
		if _wedges.size() > 6:
			_wedges.pop_front()
	if amount > 15.0:
		splatter(amount / 40.0)


## A little blood flecked onto the edges of the "lens" (never across the middle of the view).
func splatter(amount: float, color := Color(0.45, 0.0, 0.0)) -> void:
	var vp := get_viewport().get_visible_rect().size
	for i in clampi(int(amount * 2.0), 1, 3):
		var t := TextureRect.new()
		t.texture = Gore.splats.pick_random()
		var s := randf_range(110.0, 240.0) * clampf(amount, 0.6, 1.2)
		t.size = Vector2(s, s)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var u := randf()
		match randi() % 4:
			0: t.position = Vector2(-s * 0.45, u * vp.y - s * 0.5)
			1: t.position = Vector2(vp.x - s * 0.55, u * vp.y - s * 0.5)
			2: t.position = Vector2(u * vp.x - s * 0.5, -s * 0.45)
			_: t.position = Vector2(u * vp.x - s * 0.5, vp.y - s * 0.55)
		t.pivot_offset = t.size * 0.5
		t.rotation = randf() * TAU
		t.self_modulate = Color(color.r, color.g, color.b, 0.6)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_splatter.add_child(t)
	while _splatter.get_child_count() > 8:
		_splatter.get_child(0).free()


func boss(show: bool, name := "", frac := 1.0, heads := "") -> void:
	_boss_on = show
	if not show:
		return
	if frac < _boss_frac - 0.0001:
		_boss_flash = 1.0
	if name != _boss_name:
		_boss_ghost = frac
	_boss_name = name
	_boss_frac = clampf(frac, 0.0, 1.0)
	_boss_heads = heads


func death_screen(show: bool) -> void:
	_dead.visible = show


func victory(text: String) -> void:
	_victory_text.text = text
	_victory.visible = true
