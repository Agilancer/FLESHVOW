class_name HordeMode
extends Node
## THE ENDLESS HORDE: locked in the ossuary hall, survive escalating waves of the dead.
## Each wave cleared pays a bonus, restocks you, and every early wave unlocks another gun.

const CAP := 34
const POINTS := [
	Vector3(-11, 0.1, 76), Vector3(11, 0.1, 76), Vector3(-16, 0.1, 76), Vector3(16, 0.1, 76),
	Vector3(-16, 0.1, 42), Vector3(16, 0.1, 42), Vector3(-10, 0.1, 42), Vector3(10, 0.1, 42),
	Vector3(-16, 0.1, 52), Vector3(16, 0.1, 52), Vector3(-16, 0.1, 64), Vector3(16, 0.1, 66),
	Vector3(0, 0.1, 42.5), Vector3(0, 0.1, 76), Vector3(-5, 0.1, 46), Vector3(5, 0.1, 72),
	Vector3(-15.5, 5.1, 48), Vector3(15.5, 5.1, 50), Vector3(-15.5, 5.1, 70), Vector3(15.5, 5.1, 72),
]
const UNLOCK := {2: "grinder", 3: "impaler", 4: "mortar", 5: "skullcaster", 6: "exsang"}
const FLAVOR := ["They smell you.", "More are clawing up.", "The floor is soft with them.", "They do not tire.",
	"The bells cannot drown them out.", "Something larger walks with them.", "They remember your face.",
	"The ossuary is overflowing.", "There is no bottom to this well."]

var wave := 0
var state := "break"
var _to_spawn := 0
var _alive: Array = []
var _spawn_t := 0.0
var _break_t := 4.0
var _over := false
var _heavy_left := 0


func _ready() -> void:
	Game.callout("THE ENDLESS HORDE", Color(0.95, 0.2, 0.06))
	Game.hud.hint("Survive. Every wave cleared restocks you and pays a bonus. New guns at waves 2-6.", 7.0)


func _process(delta: float) -> void:
	var p := Game.player
	if p == null or _over:
		return
	if p.dead:
		_game_over()
		return
	_alive = _alive.filter(func(e): return is_instance_valid(e) and not e.is_dead())
	Game.hud.set_wave(wave, _alive.size() + _to_spawn, state == "break", _break_t)
	match state:
		"break":
			_break_t -= delta
			if _break_t <= 0.0:
				_start_wave()
		"wave":
			_spawn_t -= delta
			if _to_spawn > 0 and _spawn_t <= 0.0 and _alive.size() < CAP:
				_spawn_t = maxf(0.07, 0.32 - wave * 0.03) * randf_range(0.5, 1.3)
				_spawn_one(p)
			if _to_spawn <= 0 and _alive.is_empty():
				_end_wave()


func _start_wave() -> void:
	wave += 1
	state = "wave"
	_to_spawn = 22 + wave * 12
	_heavy_left = maxi(0, (wave - 2) / 2)
	Game.hud.title("WAVE %d" % wave, FLAVOR[(wave - 1) % FLAVOR.size()])
	Game.snd2d("bell", -4.0, 1.0 + wave * 0.02, 0.0)
	Game.snd2d("bigroar", -8.0, 0.6)


func _spawn_one(p: Player) -> void:
	var options: Array = []
	for pt: Vector3 in POINTS:
		if pt.distance_to(p.global_position) > 7.0:
			options.append(pt)
	if options.is_empty():
		return
	var at: Vector3 = options.pick_random() + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2))
	var kind := "shambler"
	var r := randf()
	if _heavy_left > 0 and r < 0.06:
		_heavy_left -= 1
		kind = ["bloater", "ogre", "demon", "bloater_armored"][mini((wave - 3) / 2, 3)] if wave >= 3 else "bloater"
	elif wave >= 5 and r < 0.1:
		kind = "necro"
	elif wave >= 4 and r < 0.18:
		kind = "spider"
	elif wave >= 2 and r < 0.3 + wave * 0.02:
		kind = "walker"
	_to_spawn -= 1
	var mode := "rise" if at.y < 1.0 and kind in ["shambler", "walker", "necro"] else "drop"
	_alive.append(Game.level.foe(kind, at, mode))


func _end_wave() -> void:
	state = "break"
	_break_t = 8.0
	var bonus := 1000 * wave
	Game.add_score(bonus)
	Game.callout("WAVE %d CLEARED  +%d" % [wave, bonus], Color(1.0, 0.8, 0.3))
	Game.snd2d("pickup", -2.0, 0.6)
	var lv := Game.level
	lv.item("health", "heart" if wave % 3 == 0 else "vial", Vector3(-5, 0, 52))
	lv.item("health", "vial", Vector3(5, 0, 68))
	lv.item("armor", "ribcage" if wave % 2 == 0 else "shard", Vector3(0, 0, 64))
	var w := Game.player.weapons
	for kind in w.ammo.keys():
		w.add_ammo(kind, int(WeaponSystem.AMMO_MAX[kind] * 0.35))
	if UNLOCK.has(wave) and not w.owned.has(UNLOCK[wave]):
		lv.item("weapon", UNLOCK[wave], Vector3(0, 1.0, 58))
	if wave % 4 == 0:
		lv.item("frenzy", "", Vector3(0, 0.0, 50))


func _game_over() -> void:
	_over = true
	var new_score := Game.save_best("horde_score", Game.score)
	var new_wave := Game.save_best("horde_wave", wave)
	var best_s: int = Game.load_best("horde_score", 0)
	var best_w: int = Game.load_best("horde_wave", 0)
	var lines := "Reached wave %d   ·   Score %s   ·   %d slain\n" % [wave, Hud.commas(Game.score), Game.kills]
	lines += ("NEW BEST!  " if new_score or new_wave else "") + "Best: wave %d   ·   %s\n\n" % [best_w, Hud.commas(best_s)]
	lines += "Press R to rise again   ·   T for the title screen"
	Game.hud.death_text("THE HORDE TAKES YOU", lines)
