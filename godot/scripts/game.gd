extends Node
## Autoload "Game": shared services — sound, materials, explosions, messages, atmosphere.

const L_WORLD := 1
const L_PLAYER := 2
const L_ENEMY := 4
const L_HITBOX := 8
const L_TRIGGER := 16
const L_GIB := 32
const SHOT_MASK := L_WORLD | L_HITBOX

const SFX_DIR := "res://assets/bm/sfx/"
const MUSIC_DIR := "res://assets/bm/music/"
const TEX_DIR := "res://assets/bm/tex/"

var player: Player
var level: Node3D
var hud: Hud
var env: Environment
var key_light: DirectionalLight3D
var menu: Node
## A finger has touched the screen (or this is a phone): on-screen controls are in use.
var touch := false
## Phones and tablets: touch controls and a lighter rendering load.
var mobile := false
var kills := 0
var total_enemies := 0
var start_msec := 0
var boss_dead := false
## "campaign" or "horde"; survives scene reloads because this is an autoload.
var mode := "campaign"
## True once the title screen has been dismissed for this session (reloads skip straight in).
var skip_title := false
var score := 0
var deaths := 0
var gibs_made := 0
var _save := ConfigFile.new()
const SAVE_PATH := "user://fleshvow.cfg"

var _streams := {}
var _groups := {
	"squelch": ["squelching_1", "squelching_2", "squelching_3", "squelching_4"],
	"crunch": ["crunch", "crunch_quick", "crunch_splat", "crunch_splat_2"],
	"splat": ["splat_quick", "crunch_splat", "crunch_splat_2"],
	"step": ["stone_walk_1", "stone_walk_2", "stone_walk_3", "stone_walk_4"],
	"wade": ["water_walk_1", "water_walk_2"],
	"fireball": ["fireball_1", "fireball_2", "fireball_3"],
	"impact": ["spell_impact_1", "spell_impact_2", "spell_impact_3"],
	"rubble": ["rock_wall_1", "rock_wall_2"],
	"groan_synth": ["groan_0", "groan_1", "groan_2", "groan_3", "groan_4", "groan_5"],
}
## Recorded CC0 sounds in assets/sfx override the synthesised ones; name~N files are variants.
const REC_DIR := "res://assets/sfx/"
var _variants := {}
var _drone: AudioStreamPlayer
var _pool3d: Array[AudioStreamPlayer3D] = []
var _pool3d_i := 0
var _pool2d: Array[AudioStreamPlayer] = []
var _pool2d_i := 0
var _music: AudioStreamPlayer
var _music_name := ""
var _tex := {}
var _mats := {}
var _scenes := {}
var _snd_cool := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_save.load(SAVE_PATH)
	mobile = OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile") or "--mobile" in OS.get_cmdline_user_args()
	touch = mobile
	for i in 48:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 90.0
		p.unit_size = 7.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_pool3d.append(p)
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool2d.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -9.0
	add_child(_music)
	_streams.merge(Sfx.build())
	_load_recordings()
	_setup_buses()
	for p in _pool3d:
		p.bus = "World"
	for p in _pool2d:
		p.bus = "Near"
	_drone = AudioStreamPlayer.new()
	_drone.volume_db = -15.0
	_drone.bus = "World"
	var ds := stream("drone")
	if ds is AudioStreamOggVorbis:
		ds.loop = true
	_drone.stream = ds
	add_child(_drone)
	Gore.init()


# ---------------------------------------------------------------- sound
func stream(name: String) -> AudioStream:
	if _variants.has(name):
		return _variants[name].pick_random()
	if _groups.has(name):
		name = _groups[name].pick_random()
	if _streams.has(name):
		return _streams[name]
	var path := SFX_DIR + name + ".mp3"
	if ResourceLoader.exists(path):
		_streams[name] = load(path)
		return _streams[name]
	push_warning("missing sound " + name)
	_streams[name] = null
	return null


func _load_recordings() -> void:
	var names := ResourceLoader.list_directory(REC_DIR)
	for f: String in names:
		f = f.trim_suffix(".import").trim_suffix(".remap")
		if not f.ends_with(".ogg"):
			continue
		var res := load(REC_DIR + f) as AudioStream
		if res == null:
			continue
		var base := f.get_basename()
		if "~" in base:
			var key := base.get_slice("~", 0)
			if not _variants.has(key):
				_variants[key] = []
			if not res in _variants[key]:
				_variants[key].append(res)
		else:
			_streams[base] = res
	if _tool_run():
		print("[sfx] recorded: %d variant sets, %d names" % [_variants.size(), names.size()])


## Stone rooms: a reverb send for everything in the world, a short room on close sounds (guns,
## UI), and a limiter on the master so a horde can never clip.
func _setup_buses() -> void:
	if AudioServer.get_bus_index("World") != -1:
		return
	var master := AudioServer.get_bus_index("Master")
	var lim := AudioEffectLimiter.new()
	lim.ceiling_db = -0.5
	lim.threshold_db = -3.0
	AudioServer.add_bus_effect(master, lim)
	for spec in [["World", 0.62, 0.24], ["Near", 0.45, 0.12]]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, spec[0])
		AudioServer.set_bus_send(i, "Master")
		var rv := AudioEffectReverb.new()
		rv.room_size = spec[1]
		rv.damping = 0.55
		rv.spread = 0.8
		rv.wet = spec[2] * (0.7 if mobile else 1.0)
		rv.dry = 1.0
		rv.predelay_msec = 22.0
		rv.hipass = 0.15
		AudioServer.add_bus_effect(i, rv)


func play_drone(on: bool) -> void:
	if _drone and on != _drone.playing:
		if on:
			_drone.play()
		else:
			_drone.stop()


## Positional sound. `cool` limits how often the same sound may start (seconds).
func snd(name: String, pos: Vector3, vol_db := 0.0, pitch := 1.0, var_pitch := 0.08, cool := 0.0) -> void:
	if cool > 0.0:
		var now := Time.get_ticks_msec() / 1000.0
		if _snd_cool.get(name, -10.0) > now - cool:
			return
		_snd_cool[name] = now
	var s := stream(name)
	if s == null:
		return
	var p := _pool3d[_pool3d_i]
	_pool3d_i = (_pool3d_i + 1) % _pool3d.size()
	p.stream = s
	p.volume_db = vol_db
	p.pitch_scale = maxf(0.05, pitch * (1.0 + randf_range(-var_pitch, var_pitch)))
	p.global_position = pos
	p.play()


func snd2d(name: String, vol_db := 0.0, pitch := 1.0, var_pitch := 0.05) -> void:
	var s := stream(name)
	if s == null:
		return
	var p := _pool2d[_pool2d_i]
	_pool2d_i = (_pool2d_i + 1) % _pool2d.size()
	p.stream = s
	p.volume_db = vol_db
	p.pitch_scale = pitch * (1.0 + randf_range(-var_pitch, var_pitch))
	p.play()


func music(name: String, vol_db := -9.0) -> void:
	if name == _music_name:
		return
	_music_name = name
	var path := MUSIC_DIR + name + ".mp3"
	if not ResourceLoader.exists(path):
		return
	var s: AudioStreamMP3 = load(path)
	s.loop = true
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", -40.0, 1.2)
	tw.tween_callback(func():
		_music.stream = s
		_music.play())
	tw.tween_property(_music, "volume_db", vol_db, 2.0)


# ---------------------------------------------------------------- resources
func scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]


func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		var path := TEX_DIR + name + ".webp"
		_tex[name] = load(path) if ResourceLoader.exists(path) else null
	return _tex[name]


## World-space triplanar material from a bm texture set (name_c colour, name_d normal).
func mat(name: String, tile := 4.0, tint := Color.WHITE, rough := 0.8, emission := Color.BLACK) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s" % [name, tile, tint, rough, emission]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(name + "_c")
	m.albedo_color = tint
	var n := tex(name + "_d")
	if n:
		m.normal_enabled = true
		m.normal_texture = n
		m.normal_scale = 1.4
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / tile
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if emission != Color.BLACK:
		m.emission_enabled = true
		m.emission = emission
	_mats[key] = m
	return m


func flat_mat(color: Color, emission := 0.0, rough := 0.6, unshaded := false) -> StandardMaterial3D:
	var key := "flat|%s|%s|%s|%s" % [color, emission, rough, unshaded]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = emission
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m


# ---------------------------------------------------------------- combat helpers
func shot(from: Vector3, to: Vector3, exclude: Array[RID] = [], mask := SHOT_MASK) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, exclude)
	q.collide_with_areas = true
	return player.get_world_3d().direct_space_state.intersect_ray(q) if player else {}


func world_ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, L_WORLD)
	return get_viewport().get_world_3d().direct_space_state.intersect_ray(q)


## Radius damage to everything in group "damageable" (enemies, skulls, the boss) and the player.
func explode(pos: Vector3, radius: float, damage: float, by_player := true, knock := 14.0, fx_scale := 1.0) -> void:
	Gore.explosion_fx(pos, radius * fx_scale)
	snd("explosion", pos, 4.0, 1.0 / sqrt(maxf(fx_scale, 0.4)), 0.12)
	snd("rubble", pos, -4.0)
	for n in get_tree().get_nodes_in_group("damageable"):
		if not is_instance_valid(n) or not n.has_method("take_explosion"):
			continue
		if not by_player and n is Enemy:
			continue
		n.take_explosion(pos, radius, damage, knock)
	for g in get_tree().get_nodes_in_group("gibs"):
		if is_instance_valid(g) and g is RigidBody3D:
			var d: float = g.global_position.distance_to(pos)
			if d < radius * 1.6:
				var dir: Vector3 = (g.global_position - pos).normalized() + Vector3.UP * 0.6
				g.apply_central_impulse(dir * (1.0 - d / (radius * 1.6)) * 6.0 * g.mass)
	if player:
		player.take_explosion(pos, radius, damage, knock, by_player)
		var dist := player.global_position.distance_to(pos)
		player.add_trauma(clampf(1.0 - dist / (radius * 4.0), 0.0, 0.8))


const COMBO_WINDOW := 2.6
const COMBO_NAMES := [[10, "GORE GOD"], [7, "SLAUGHTERHOUSE"], [5, "MASSACRE"], [4, "CARNAGE"], [3, "TRIPLE KILL"], [2, "DOUBLE KILL"]]
var combo := 0
var _combo_msec := 0
var _hitstop_until := 0
var _hitstop_off := true


## Fresh run: called by the level when it is built.
func reset_run() -> void:
	kills = 0
	total_enemies = 0
	boss_dead = false
	zone = ""
	score = 0
	deaths = 0
	gibs_made = 0
	combo = 0
	start_msec = Time.get_ticks_msec()
	Engine.time_scale = 1.0


func add_score(points: int) -> void:
	score += points


func combo_mult() -> float:
	return 1.0


## Automated test runs must never write the player's records.
func _tool_run() -> bool:
	for a in ["--playtest", "--shots", "--probe"]:
		if a in OS.get_cmdline_user_args():
			return true
	return false


func load_best(key: String, default: Variant = 0) -> Variant:
	return _save.get_value("best", key, default)


## Stores value if it beats the old record (higher is better unless lower_better). Returns true on a new record.
func save_best(key: String, value: Variant, lower_better := false) -> bool:
	if _tool_run():
		return false
	var old: Variant = _save.get_value("best", key, null)
	if old != null and ((value >= old) if lower_better else (value <= old)):
		return false
	_save.set_value("best", key, value)
	_save.save(SAVE_PATH)
	return true


func force_best(key: String, value: Variant) -> void:
	if _tool_run():
		return
	_save.set_value("best", key, value)
	_save.save(SAVE_PATH)


## Campaign grade from final score.
static func rank_for(points: int) -> String:
	for r in [[62000, "S"], [50000, "A"], [38000, "B"], [26000, "C"]]:
		if points >= r[0]:
			return r[1]
	return "D"


func enemy_killed(e: Node) -> void:
	kills += 1
	var now := Time.get_ticks_msec()
	combo = combo + 1 if now - _combo_msec < int(COMBO_WINDOW * 1000.0) else 1
	_combo_msec = now
	var base := 100
	if e is Node3D and is_instance_valid(e) and e.get("max_hp") != null:
		base = clampi(int(e.get("max_hp")) * 2, 60, 1500)
	add_score(int(base * combo_mult()))
	if hud:
		hud.update_kills()
	# blood motes: the dead feed you, bigger things more
	if e is Node3D and is_instance_valid(e):
		var pos: Vector3 = e.aim_point() if e.has_method("aim_point") else (e as Node3D).global_position + Vector3.UP
		var hp_max: float = e.get("max_hp") if e.get("max_hp") != null else 60.0
		BloodMote.burst(pos, clampi(int(hp_max / 45.0) + 1, 2, 7))


## Freeze-frame punch for big hits. Restored by the wall clock in _process, so it can never stick.
func hitstop(duration: float, scale := 0.12) -> void:
	# freeze-frames read as arcade: kept as an API, switched off
	if _hitstop_off:
		return
	var now := Time.get_ticks_msec()
	# one punch at a time: chains of gibs shouldn't turn into a slideshow
	if now < _hitstop_until + 300:
		return
	_hitstop_until = now + int(minf(duration, 0.08) * 1000.0)
	Engine.time_scale = scale


func _process(_delta: float) -> void:
	if Engine.time_scale != 1.0 and Time.get_ticks_msec() >= _hitstop_until:
		Engine.time_scale = 1.0


func message(text: String, color := Color(0.85, 0.75, 0.6), dur := 2.5) -> void:
	if hud:
		hud.feed(text, color, dur)


func callout(text: String, color := Color(0.9, 0.1, 0.05)) -> void:
	if hud:
		hud.callout(text, color)


# ---------------------------------------------------------------- atmosphere
## Grimdark in look, not in visibility: hazy warm fog, strong ambient fill and a soft key light
## per zone so the architecture and every enemy always read.
const ZONES := {
	"gate": {"title": "THE CHARNEL GATE", "sub": "Where the bellmen buried what would not stay buried", "fog": Color(0.3, 0.25, 0.21), "dens": 0.0075, "vol": Color(0.25, 0.14, 0.08), "amb": Color(0.62, 0.53, 0.46), "amb_e": 2.3, "key": Color(1.0, 0.8, 0.62), "key_e": 0.75, "music": "dark_2"},
	"fen": {"title": "THE ROT FEN", "sub": "The drowned do not float. They wait.", "fog": Color(0.3, 0.36, 0.26), "dens": 0.0085, "vol": Color(0.2, 0.3, 0.1), "amb": Color(0.56, 0.62, 0.5), "amb_e": 3.3, "key": Color(0.85, 1.0, 0.72), "key_e": 0.7, "music": "dark_4"},
	"foundry": {"title": "THE RENDERING FOUNDRY", "sub": "Tallow, bonemeal, and the rest is sold as meat", "fog": Color(0.34, 0.21, 0.13), "dens": 0.0042, "vol": Color(0.5, 0.15, 0.04), "amb": Color(0.66, 0.52, 0.42), "amb_e": 3.3, "key": Color(1.0, 0.7, 0.46), "key_e": 1.1, "music": "action_3"},
	"belfry": {"title": "THE FROSTBITTEN BELFRY", "sub": "Ring the bell and something below answers", "fog": Color(0.27, 0.27, 0.33), "dens": 0.0055, "vol": Color(0.25, 0.2, 0.3), "amb": Color(0.54, 0.54, 0.64), "amb_e": 2.3, "key": Color(0.78, 0.84, 1.0), "key_e": 0.85, "music": "dark_4"},
	"maw": {"title": "THE MAW OF FLESHVOW", "sub": "It has three mouths and it is always hungry", "fog": Color(0.33, 0.14, 0.11), "dens": 0.006, "vol": Color(0.45, 0.04, 0.03), "amb": Color(0.64, 0.4, 0.35), "amb_e": 2.2, "key": Color(1.0, 0.55, 0.42), "key_e": 0.75, "music": "action_5"},
}
var zone := ""


func set_zone(id: String, announce := true) -> void:
	if id == zone or not ZONES.has(id) or env == null:
		return
	zone = id
	var z: Dictionary = ZONES[id]
	var tw := create_tween().set_parallel(true)
	tw.tween_property(env, "fog_light_color", z["fog"], 2.5)
	tw.tween_property(env, "fog_density", z["dens"], 2.5)
	tw.tween_property(env, "volumetric_fog_albedo", z["vol"], 2.5)
	tw.tween_property(env, "ambient_light_color", z["amb"], 2.5)
	tw.tween_property(env, "ambient_light_energy", z["amb_e"], 2.5)
	if key_light:
		tw.tween_property(key_light, "light_color", z["key"], 2.5)
		tw.tween_property(key_light, "light_energy", z["key_e"], 2.5)
	if not boss_dead:
		music(z["music"])
	if announce and hud:
		hud.title(z["title"], z["sub"])
