class_name BossHydra
extends CharacterBody3D
## THE GRAVEHART HYDRA. Bone-armoured body; three heads that bite, claw-stomp and breathe fire.
## Sever all three before they regrow and it collapses, exposing its heart. Three phases.

const SCALE := 13.0
const K := SCALE / 10.0
const HEART_MAX := 2600.0
const HEAD_HP := [420.0, 520.0, 620.0]
const REGROW := [13.0, 11.0, 9.0]
const ATTACKS := {
	"attack_bite": {"hits": [[20, "m"]], "need": ["m"]},
	"attack_triple_bite": {"hits": [[20, "r"], [36, "l"], [52, "m"]], "need": []},
	"attack_claw": {"hits": [[31, "R"], [55, "L"]], "need": []},
	"attack_tail_sweep": {"hits": [[30, "tail"]], "need": []},
	"attack_stomp": {"hits": [[34, "stomp"]], "need": []},
	"attack_fire_cone": {"fire": [["m", 34, 84]], "need": ["m"]},
	"attack_fire_triple": {"fire": [["r", 36, 84], ["l", 44, 88], ["m", 52, 92]], "need": []},
	"attack_fire_sweep": {"fire": [["r", 32, 86], ["l", 32, 86]], "need": []},
}

var arena_center := Vector3.ZERO
var arena_radius := 26.0
var floor_y := 0.0
var heart_hp := HEART_MAX
var phase := 0
var state := "dormant"
var heads := {}
var model: Node3D
var skel: Skeleton3D
var ap: AnimationPlayer
var mod: SeverModifier
var scene_res: PackedScene

var _t := 0.0
var _anim := ""
var _anim_len := 0.0
var _speed := 1.0
var _events: Array = []
var _fire: Array = []
var _fire_cd := 0.0
var _sweep := 0.0
var _think := 2.0
var _summon_t := 18.0
var _tide_t := 20.0
var _tide_y := -100.0
var _tide: MeshInstance3D
var _tide_state := 0.0
var _hint_cd := 0.0
var _heart: Node3D
var _heart_area: Area3D
var _body_areas: Array[Area3D] = []
var _collapse_t := 0.0
var _rings: Array = []
var _dying_t := 0.0
var _heart_base := 1.0


func _ready() -> void:
	add_to_group("damageable")
	collision_layer = Game.L_ENEMY
	collision_mask = Game.L_WORLD | Game.L_PLAYER
	scene_res = Game.scene("res://assets/bm/monsters/bone_hydra.glb")
	model = scene_res.instantiate()
	add_child(model)
	model.rotation.y = PI
	model.scale = Vector3.ONE * SCALE
	ap = model.find_children("*", "AnimationPlayer", true, false)[0]
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	for n in ap.get_animation_list():
		var a := ap.get_animation(n)
		a.loop_mode = Animation.LOOP_LINEAR if (n == "idle" or n.begins_with("walk") or n.begins_with("run")) else Animation.LOOP_NONE
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 20.0
	mod = SeverModifier.new()
	skel.add_child(mod)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.6, 4.6, 6.5) * K
	cs.shape = box
	cs.position = Vector3(0, 2.8, 0.6) * K
	add_child(cs)
	var sk_scale := skel.global_transform.basis.get_scale().x
	for h in ["l", "m", "r"]:
		var cut := skel.find_bone(h + "_3")
		var head := skel.find_bone(h + "_head")
		var a1 := _area(head, "", 1.25 * K / sk_scale, "head_" + h, Vector3.ZERO)
		var a2 := _area(cut, h + "_head", 0.6 * K / sk_scale, "head_" + h, Vector3.ZERO)
		heads[h] = {"cut_bone": cut, "head_bone": head, "hp": HEAD_HP[0], "cut": false, "regrow": 0.0, "grow": 1.0, "areas": [a1, a2]}
	for spec in [["chest", 2.3], ["pelvis", 2.0], ["spine_1", 2.0]]:
		_body_areas.append(_area(skel.find_bone(spec[0]), "", spec[1] / sk_scale, "body", Vector3.ZERO))
	for ba in _body_areas:
		var bs := ba.get_child(0) as CollisionShape3D
		(bs.shape as SphereShape3D).radius *= K
	_heart_area = _area(skel.find_bone("chest"), "", 1.8 * K / sk_scale, "heart", Vector3.ZERO)
	_heart_area.collision_layer = 0
	_heart = MeshInstance3D.new()
	(_heart as MeshInstance3D).mesh = Gore.meat_meshes[2]
	(_heart as MeshInstance3D).material_override = Game.flat_mat(Color(0.9, 0.05, 0.05), 3.0, 0.2)
	_heart_base = 16.0 * K / sk_scale
	_heart.scale = Vector3.ONE * _heart_base
	_heart_area.get_parent().add_child(_heart)
	_heart.visible = false
	var hl := OmniLight3D.new()
	hl.light_color = Color(1, 0.1, 0.05)
	hl.light_energy = 6.0
	hl.omni_range = 12.0
	_heart.add_child(hl)
	var key := OmniLight3D.new()
	key.light_color = Color(1.0, 0.82, 0.66)
	key.light_energy = 3.0
	key.omni_range = 20.0
	key.position = Vector3(0, 9.0, -7.0)
	add_child(key)
	visible = false


func _area(bone: int, end_bone: String, r: float, part: String, offset: Vector3) -> Area3D:
	var att := BoneAttachment3D.new()
	skel.add_child(att)
	att.bone_idx = bone
	var area := Area3D.new()
	area.collision_layer = Game.L_HITBOX
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("owner", self)
	area.set_meta("part", part)
	att.add_child(area)
	var cs := CollisionShape3D.new()
	var rest := skel.get_bone_global_rest(bone)
	if end_bone != "":
		var e := skel.find_bone(end_bone)
		var p0 := rest.origin
		var p1 := skel.get_bone_global_rest(e).origin
		var c := CapsuleShape3D.new()
		c.radius = r
		c.height = p0.distance_to(p1) + r * 2.0
		cs.shape = c
		var y := (p1 - p0).normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		cs.transform = rest.affine_inverse() * Transform3D(Basis(x, y, x.cross(y)), (p0 + p1) * 0.5)
	else:
		var s := SphereShape3D.new()
		s.radius = r
		cs.shape = s
		cs.position = offset
	area.add_child(cs)
	return area


func is_dead() -> bool:
	return state == "dying" or state == "dead"


func aim_point() -> Vector3:
	var live := heads.keys().filter(func(k): return not heads[k]["cut"])
	if state == "collapse" or live.is_empty():
		return _bone_pos(skel.find_bone("chest"))
	return _bone_pos(heads[live[0]]["head_bone"])


func _bone_pos(b: int) -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(b).origin


# ------------------------------------------------------------------ flow
func activate() -> void:
	if state != "dormant":
		return
	state = "emerge"
	visible = true
	global_position = Vector3(arena_center.x, floor_y - 11.0 * K, arena_center.z)
	_play("taunt_roar", 0.0, 0.8)
	Game.snd("bigroar", arena_center, 12.0, 0.55)
	Game.snd("rubble", arena_center, 10.0, 0.5)
	var tw := create_tween()
	tw.tween_property(self, "global_position:y", floor_y, 4.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		state = "idle"
		phase = 1
		_think = 1.5)
	for i in 8:
		Gore.burst(arena_center + Vector3(randf_range(-6, 6), 0.5, randf_range(-6, 6)), Vector3.UP, 80, 2.5, 4)
	Game.player.add_trauma(1.0)
	Game.hud.title("THE GRAVEHART HYDRA", "Its hide is bone. Its heads are not.")
	Game.hud.hint("Sever all three heads before they regrow — then destroy the heart", 7.0)
	_update_bar()


func _physics_process(delta: float) -> void:
	if state == "dormant":
		return
	_t += delta
	_hint_cd -= delta
	_tide_logic(delta)
	_rings_logic(delta)
	var p := Game.player
	if state == "emerge":
		if randf() < 0.3:
			Gore.burst(global_position + Vector3(randf_range(-4, 4), 11.0 - (global_position.y - floor_y), randf_range(-4, 4)), Vector3.UP, 20, 2.0, 0)
		p.add_trauma(0.05)
		return
	if state == "dying":
		_dying(delta)
		return
	if state == "dead":
		return
	_regrow_logic(delta)
	if state == "collapse":
		_collapse_t -= delta
		_heart.scale = Vector3.ONE * _heart_base * (1.0 + absf(sin(_t * 5.0)) * 0.18)
		if randf() < 0.2:
			Gore.burst(_bone_pos(skel.find_bone("chest")), Vector3.UP, 15, 1.0, 0)
		if _collapse_t <= 0.0:
			_end_collapse()
		return
	var to := p.global_position - global_position
	var dist := Vector2(to.x, to.z).length()
	if state == "attack":
		_face(p.global_position, delta, 0.5 + phase * 0.15)
		_attack_events(p)
		if _t >= _anim_len:
			state = "idle"
			_think = randf_range(0.6, 1.4) / phase
		return
	# idle / walk
	_face(p.global_position, delta, 1.0 + phase * 0.3)
	_think -= delta
	_summon_t -= delta
	if phase >= 2 and _summon_t <= 0.0:
		_summon_t = randf_range(18.0, 24.0) - phase * 2.0
		_start("taunt_roar")
		_summon()
		return
	if _think <= 0.0 and not p.dead:
		_choose(dist, to)
		return
	if dist > 15.0 * K:
		var dir := Vector3(to.x, 0, to.z).normalized()
		var next := global_position + dir * 2.6 * delta * (1.0 + phase * 0.2)
		if Vector2(next.x - arena_center.x, next.z - arena_center.z).length() < arena_radius - 6.0:
			global_position = next
		_play("walk_lumber", 0.3, 1.0 + phase * 0.15)
	else:
		_play("idle", 0.4)


func _face(target: Vector3, delta: float, rate: float) -> void:
	var to := target - global_position
	var want := atan2(-to.x, -to.z)
	var diff := wrapf(want - rotation.y, -PI, PI)
	rotation.y += clampf(diff, -rate * delta, rate * delta)


func _live(h: String) -> bool:
	return heads.has(h) and not heads[h]["cut"] and heads[h]["grow"] > 0.9


func _choose(dist: float, to: Vector3) -> void:
	var opts: Array = []
	var behind := Vector3(to.x, 0, to.z).normalized().dot(-global_basis.z) < -0.2
	if dist < 15.0 * K:
		if behind:
			opts += ["attack_tail_sweep", "attack_tail_sweep", "attack_stomp"]
		else:
			opts += ["attack_triple_bite", "attack_claw", "attack_stomp"]
			if _live("m"):
				opts += ["attack_bite", "attack_bite"]
			if _live("m"):
				opts.append("attack_fire_cone")
	elif dist < 34.0:
		if _live("m"):
			opts += ["attack_fire_cone", "attack_fire_cone"]
		opts.append("attack_stomp")
		if phase >= 2:
			opts += ["attack_fire_triple", "attack_fire_triple"]
		if phase >= 3:
			opts += ["attack_fire_sweep", "attack_fire_sweep"]
	else:
		if phase >= 2:
			opts.append("attack_fire_triple")
		if phase >= 3:
			opts.append("attack_fire_sweep")
	if opts.is_empty():
		_think = 0.5
		return
	_start(opts.pick_random())


func _start(anim: String) -> void:
	state = "attack"
	_t = 0.0
	_speed = 0.95 + phase * 0.12
	_anim_len = _play(anim, 0.2, _speed, true)
	_events = []
	_fire = []
	var spec: Dictionary = ATTACKS.get(anim, {})
	for h in spec.get("hits", []):
		_events.append([h[0] / 30.0 / _speed, h[1]])
	for f in spec.get("fire", []):
		_fire.append([f[0], f[1] / 30.0 / _speed, f[2] / 30.0 / _speed])
	if anim.begins_with("attack_fire"):
		Game.snd("bigroar", global_position, 6.0, 0.8)
		_sweep = 0.0
	elif randf() < 0.5:
		Game.snd("roar", global_position, 6.0, 0.6)


func _play(anim: String, blend := 0.2, speed := 1.0, restart := false) -> float:
	if not ap.has_animation(anim):
		return 1.0
	ap.speed_scale = speed
	if restart or ap.current_animation != anim:
		ap.play(anim, blend)
		if restart:
			ap.seek(0.0, true)
	_anim = anim
	return ap.get_animation(anim).length / speed


func _attack_events(p: Player) -> void:
	while not _events.is_empty() and _t >= _events[0][0]:
		var ev: Array = _events.pop_front()
		var who: String = ev[1]
		match who:
			"l", "m", "r":
				if _live(who):
					var hp_pos := _bone_pos(heads[who]["head_bone"])
					Game.snd("crunch", hp_pos, 6.0, 0.5)
					if hp_pos.distance_to(p.global_position + Vector3.UP) < 4.8 * K:
						p.take_damage(32.0, hp_pos)
						p.launch((p.global_position - global_position).normalized() * 10.0 + Vector3.UP * 5.0)
						Game.hud.splatter(1.0)
			"L", "R":
				var paw := _bone_pos(skel.find_bone(who + "_fore_paw"))
				Gore.dust(paw, Vector3.UP)
				Game.snd("rubble", paw, 6.0, 0.6)
				p.add_trauma(0.3)
				if paw.distance_to(p.global_position) < 5.0 * K:
					p.take_damage(28.0, paw)
					Game.hud.splatter(0.8)
			"tail":
				var tp := _bone_pos(skel.find_bone("tail_6"))
				Game.snd("rocket", tp, 6.0, 0.4)
				var d := p.global_position.distance_to(global_position)
				if (tp.distance_to(p.global_position) < 7.0 * K or d < 10.0 * K) and p.global_position.y < floor_y + 2.0:
					p.take_damage(26.0, tp)
					p.launch((p.global_position - global_position).normalized() * 18.0 + Vector3.UP * 7.0)
			"stomp":
				Game.snd("explosion", global_position, 10.0, 0.5)
				p.add_trauma(0.7)
				_spawn_ring()
				if phase >= 3:
					get_tree().create_timer(0.5).timeout.connect(_spawn_ring)
	for f in _fire:
		var h: String = f[0]
		if not _live(h) or _t < f[1] or _t > f[2]:
			continue
		if _fire_cd > 0.0:
			continue
		var head := _bone_pos(heads[h]["head_bone"])
		var target := p.global_position + Vector3.UP * 0.8 + p.velocity * 0.4
		var dir := (target - head).normalized()
		if _anim == "attack_fire_sweep":
			var k: float = (_t - f[1]) / (f[2] - f[1])
			dir = dir.rotated(Vector3.UP, deg_to_rad(lerpf(-45.0, 45.0, k) * (1.0 if h == "l" else -1.0)))
		dir = (dir + Vector3(randf_range(-0.06, 0.06), randf_range(-0.04, 0.06), randf_range(-0.06, 0.06))).normalized()
		var pr := Projectile.new()
		pr.kind = "fireball"
		pr.from_player = false
		Gore.root().add_child(pr)
		pr.launch(head + dir * 1.5, dir)
		if randf() < 0.25:
			Game.snd("fireball", head, 2.0, 0.6)
	_fire_cd -= get_physics_process_delta_time()
	if _fire_cd <= 0.0:
		_fire_cd = 0.07


func _spawn_ring() -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.92
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.material = Game.flat_mat(Color(1.0, 0.2, 0.05), 4.0, 0.5, true)
	ring.mesh = tm
	Gore.root().add_child(ring)
	ring.global_position = Vector3(global_position.x, floor_y + 0.4, global_position.z)
	_rings.append([ring, 2.0, false])


func _rings_logic(delta: float) -> void:
	var p := Game.player
	for r in _rings.duplicate():
		var ring: MeshInstance3D = r[0]
		r[1] += delta * 22.0
		var rad: float = r[1]
		ring.scale = Vector3(rad, 6.0, rad)
		var d := Vector2(p.global_position.x - ring.global_position.x, p.global_position.z - ring.global_position.z).length()
		if not r[2] and absf(d - rad) < 1.3 and p.global_position.y < floor_y + 1.2:
			r[2] = true
			p.take_damage(24.0, ring.global_position)
			p.launch(Vector3.UP * 9.0)
		if rad > arena_radius + 6.0:
			ring.queue_free()
			_rings.erase(r)


func _summon() -> void:
	Game.callout("THE MAW VOMITS UP ITS DEAD", Color(0.85, 0.1, 0.05))
	for i in 2 + phase:
		var a := randf() * TAU
		var pos := arena_center + Vector3(cos(a), 0, sin(a)) * randf_range(10.0, arena_radius - 3.0)
		pos.y = floor_y + 0.1
		var z := Enemy.spawn("walker", pos, randf() * TAU, "rise")
		z._runner = true
		Gore.burst(pos + Vector3.UP * 0.3, Vector3.UP, 40, 1.5, 2)
	for i in 1 + phase:
		var s := FlyingSkull.spawn(_bone_pos(skel.find_bone("chest")) + Vector3(randf_range(-4, 4), 4.0, randf_range(-4, 4)))
		s.wake()


# ------------------------------------------------------------------ damage
func take_hit(part: String, dmg: float, pos: Vector3, dir: Vector3, src: Dictionary) -> bool:
	if state in ["dormant", "emerge", "dying", "dead"]:
		return false
	if part.begins_with("head_"):
		var h := part.substr(5)
		var hd: Dictionary = heads[h]
		if hd["cut"] or hd["grow"] < 0.9:
			return false
		hd["hp"] -= dmg
		Gore.burst(pos, (dir + Vector3.UP * 0.4).normalized(), clampi(int(dmg), 6, 40), 1.4, 1)
		Game.snd("squelch", pos, -6.0, 0.7, 0.2, 0.05)
		if hd["hp"] <= 0.0:
			_sever_head(h, dir)
			return true
		return false
	if part == "heart":
		if state != "collapse":
			return false
		heart_hp -= dmg
		Gore.burst(pos, (dir * -1.0 + Vector3.UP).normalized(), clampi(int(dmg), 8, 50), 1.8, 1)
		Game.snd("squelch", pos, -2.0, 0.6, 0.2, 0.05)
		_update_bar()
		if heart_hp <= 0.0:
			_die()
			return true
		return false
	# bone armour
	Gore.sparks(pos, -dir, 6)
	Game.snd("ricochet", pos, -8.0, randf_range(0.8, 1.3), 0.1, 0.08)
	if _hint_cd <= 0.0:
		_hint_cd = 8.0
		Game.hud.hint("Its bones turn your shots aside — SEVER THE HEADS", 3.5)
	return false


func take_explosion(center: Vector3, radius: float, damage: float, _knock: float) -> void:
	for h in heads:
		if _live(h):
			var d := _bone_pos(heads[h]["head_bone"]).distance_to(center)
			if d < radius + 1.2:
				take_hit("head_" + h, damage * clampf(1.0 - d / (radius + 1.2), 0.2, 1.0), center, Vector3.UP, {})
	if state == "collapse":
		var d := _bone_pos(skel.find_bone("chest")).distance_to(center)
		if d < radius + 2.0:
			take_hit("heart", damage * 0.8, center, Vector3.UP, {})


func yank(_to: Vector3) -> bool:
	return false


func _sever_head(h: String, dir: Vector3) -> void:
	var hd: Dictionary = heads[h]
	hd["cut"] = true
	hd["grow"] = 0.0
	hd["regrow"] = REGROW[maxi(phase - 1, 0)]
	for a: Area3D in hd["areas"]:
		a.collision_layer = 0
	var b: int = hd["cut_bone"]
	var at := _bone_pos(b)
	Gore.limb(scene_res, model, skel, b, dir * 6.0 + Vector3.UP * 10.0, [])
	mod.set_scale_of(b, 0.0)
	Gore.stump(skel, b, 0.55 / skel.global_transform.basis.get_scale().x, 6.0)
	Gore.burst(at, Vector3.UP, 120, 3.0, 8)
	Gore.mist(at, 3.0, 20)
	Gore.chunks(at, 10, 1.4, 0.2)
	Game.snd("crunch_splat_2", at, 10.0, 0.5)
	Game.snd("bigroar", at, 8.0, 1.1)
	Game.player.add_trauma(0.5)
	var left := heads.keys().filter(func(k): return not heads[k]["cut"]).size()
	Game.callout("HEAD SEVERED — %d REMAIN" % left if left > 0 else "ALL HEADS SEVERED", Color(1.0, 0.15, 0.05))
	_update_bar()
	if left == 0:
		_start_collapse()
	elif state == "attack" and randf() < 0.5:
		state = "idle"
		_play("hurt", 0.1, 1.0, true)
		_think = 1.4


func _regrow_logic(delta: float) -> void:
	if state == "collapse":
		return
	for h in heads:
		var hd: Dictionary = heads[h]
		if hd["cut"]:
			hd["regrow"] -= delta
			if hd["regrow"] <= 0.0:
				hd["cut"] = false
				hd["grow"] = 0.01
				hd["hp"] = HEAD_HP[maxi(phase - 1, 0)]
				Game.snd("gurgle", _bone_pos(hd["cut_bone"]), 8.0, 0.4)
				Game.callout("A HEAD GROWS BACK", Color(0.8, 0.6, 0.5))
		elif hd["grow"] < 1.0:
			hd["grow"] = minf(hd["grow"] + delta / 2.5, 1.0)
			mod.set_scale_of(hd["cut_bone"], hd["grow"])
			if randf() < 0.3:
				Gore.burst(_bone_pos(hd["cut_bone"]), Vector3.UP, 10, 1.0, 0)
			if hd["grow"] >= 0.9:
				for a: Area3D in hd["areas"]:
					a.collision_layer = Game.L_HITBOX
	_update_bar()


func _start_collapse() -> void:
	state = "collapse"
	_collapse_t = 9.0
	_play("death", 0.3, 1.0, true)
	get_tree().create_timer(1.5).timeout.connect(func():
		if state == "collapse":
			ap.pause())
	_heart.visible = true
	_heart_area.collision_layer = Game.L_HITBOX
	Game.hud.hint("THE HEART IS EXPOSED — FEED IT EVERYTHING YOU HAVE", 4.0)
	Game.snd("bigroar", global_position, 10.0, 0.4)
	for b in _body_areas:
		b.collision_layer = 0


func _end_collapse() -> void:
	_heart.visible = false
	_heart_area.collision_layer = 0
	for b in _body_areas:
		b.collision_layer = Game.L_HITBOX
	var frac := heart_hp / HEART_MAX
	var new_phase := 1 if frac > 0.66 else (2 if frac > 0.33 else 3)
	if new_phase != phase:
		phase = new_phase
		Game.hud.title("IT GROWS ANGRIER", "Phase %d" % phase)
	for h in heads:
		heads[h]["cut"] = false
		heads[h]["grow"] = 0.01
		heads[h]["hp"] = HEAD_HP[phase - 1]
	state = "attack"
	_t = 0.0
	_anim_len = _play("taunt_roar", 0.3, 1.2, true)
	_events = []
	_fire = []
	Game.snd("bigroar", global_position, 12.0, 0.5)
	Game.player.add_trauma(0.6)


func _tide_logic(delta: float) -> void:
	var active := phase >= 3 and state not in ["dying", "dead", "dormant"]
	if _tide == null:
		if not active:
			return
		_tide = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = arena_radius + 8.0
		c.bottom_radius = arena_radius + 8.0
		c.height = 0.2
		c.radial_segments = 48
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.3, 0.0, 0.0)
		m.roughness = 0.08
		m.metallic_specular = 1.0
		m.emission_enabled = true
		m.emission = Color(0.15, 0.0, 0.0)
		c.material = m
		_tide.mesh = c
		Gore.root().add_child(_tide)
		_tide_y = floor_y - 1.0
		_tide.global_position = Vector3(arena_center.x, _tide_y, arena_center.z)
	_tide_t -= delta
	if not active:
		_tide_state = 0.0
	elif _tide_state == 0.0 and _tide_t <= 0.0:
		_tide_state = 1.0
		_tide_t = 12.0
		Game.hud.hint("THE BLOOD RISES — GET HIGH", 3.0)
		Game.snd("gurgle", arena_center, 10.0, 0.3)
	elif _tide_state == 1.0 and _tide_t <= 0.0:
		_tide_state = 0.0
		_tide_t = 20.0
	var target := floor_y + 3.2 if _tide_state == 1.0 else floor_y - 1.0
	_tide_y = move_toward(_tide_y, target, delta * (1.6 if _tide_state == 1.0 else 1.2))
	_tide.global_position.y = _tide_y
	var p := Game.player
	if p and not p.dead and p.global_position.y < _tide_y - 0.1 and p.global_position.distance_to(arena_center) < arena_radius + 8.0:
		if Engine.get_physics_frames() % 15 == 0:
			p.take_damage(5.0, Vector3.INF, "blood")
			Game.hud.splatter(0.15)

func _summon_check() -> void:
	pass


func _update_bar() -> void:
	var txt := ""
	for h in ["l", "m", "r"]:
		var hd: Dictionary = heads[h]
		txt += ("  [ SEVERED %ds ]  " % ceili(hd["regrow"])) if hd["cut"] else ("  [ HEAD %d%% ]  " % int(100.0 * maxf(hd["hp"], 0.0) / HEAD_HP[maxi(phase - 1, 0)]))
	if state == "collapse":
		txt = "THE HEART IS EXPOSED  %ds" % ceili(_collapse_t)
	Game.hud.boss(true, "THE GRAVEHART HYDRA", heart_hp / HEART_MAX, txt)


func _die() -> void:
	state = "dying"
	_dying_t = 0.0
	_heart_area.collision_layer = 0
	Game.hud.boss(true, "THE GRAVEHART HYDRA", 0.0, "")
	_play("death", 0.2, 0.8, true)
	Game.snd("bigroar", global_position, 14.0, 0.35)
	Game.callout("THE GRAVEHART BURSTS", Color(1.0, 0.1, 0.05))
	Game.boss_dead = true


func _dying(delta: float) -> void:
	_dying_t += delta
	Game.player.add_trauma(0.08)
	if randf() < 0.5:
		var at := global_position + Vector3(randf_range(-4, 4), randf_range(1, 6), randf_range(-4, 4))
		Gore.burst(at, Vector3.UP, 50, 2.5, 3)
		Gore.chunks(at, 3, 1.6, 0.18, 8.0)
	if _dying_t > 2.0 and _heart.visible == false:
		_heart.visible = true
	if _dying_t > 3.5 and model.visible:
		var already: Array = []
		for h in heads:
			if not heads[h]["cut"]:
				Gore.limb(scene_res, model, skel, heads[h]["cut_bone"], Vector3(randf_range(-10, 10), 18.0, randf_range(-10, 10)), already)
				already.append(heads[h]["cut_bone"])
		Game.explode(global_position + Vector3.UP * 3.0, 8.0, 0.0, true, 0.0, 2.5)
		Gore.burst(global_position + Vector3.UP * 3.0, Vector3.UP, 200, 4.0, 14)
		Gore.chunks(global_position + Vector3.UP * 3.0, 40, 2.5, 0.25, 10.0)
		Game.snd("crunch_splat_2", global_position, 14.0, 0.4)
		Game.hud.splatter(1.5)
		model.visible = false
		collision_layer = 0
		Game.hud.boss(false)
		get_tree().create_timer(3.0).timeout.connect(_victory)
		state = "dead"


func _victory() -> void:
	var secs := (Time.get_ticks_msec() - Game.start_msec) / 1000
	Game.music("dark_2", -8.0)
	# score: big clear bonus, more for a fast descent, a penalty per death
	var time_bonus := maxi(0, 1200 - secs) * 25
	Game.add_score(30000 + time_bonus - Game.deaths * 2500)
	var rank := Game.rank_for(Game.score)
	var rec_s := Game.save_best("campaign_score", Game.score)
	var rec_t := Game.save_best("campaign_time", secs, true)
	var best_rank: String = Game.load_best("campaign_rank", "")
	if best_rank == "" or "SABCD".find(rank) < "SABCD".find(best_rank):
		Game.force_best("campaign_rank", rank)
	var txt := "RANK  %s\n\nScore %s%s   ·   Time %d:%02d%s\nSlain %d   ·   Gibbed %d   ·   Deaths %d\n\n" % [rank, Hud.commas(Game.score),
		"  (NEW BEST)" if rec_s else "", secs / 60, secs % 60, "  (NEW BEST)" if rec_t else "", Game.kills, Game.gibs_made, Game.deaths]
	txt += "The bells of Bellmourn ring for no one.\n\nPress R to descend again   ·   T for the title screen"
	Game.hud.victory(txt)
	Game.player.won = true
