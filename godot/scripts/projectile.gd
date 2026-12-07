class_name Projectile
extends Node3D
## Every thrown, fired, lobbed or vomited thing. Moves by raycasting each physics step.

const SKULLS := ["skull_01", "skull_02", "skull_03", "skull_04", "skull_05", "skull_06", "skull_07", "skull_08"]

var kind := "stake"
var from_player := true
var dmg_mult := 1.0
var vel := Vector3.ZERO
var gravity := 0.0
var life := 6.0
var bounces := 0
var max_bounces := 0
var radius := 0.1
var damage := 10.0
var stuck := false
var target: Node3D = null
var owner_node: Node3D = null
var _exclude: Array[RID] = []
var _hit_times := {}
var _carry: Array = []
var _light: OmniLight3D
var _visual: Node3D
var _spin_axis := Vector3.ZERO
var _stick_fuse := -1.0
var _fx: CPUParticles3D


func launch(pos: Vector3, dir: Vector3) -> void:
	global_position = pos
	if Game.player:
		_exclude.append(Game.player.get_rid())
	match kind:
		"stake", "charged_stake":
			vel = dir * 85.0
			gravity = 3.0
			damage = 95.0
			life = 25.0
			_visual = _cyl(0.028, 1.0, Game.flat_mat(Color(0.18, 0.16, 0.15), 0.0, 0.35))
			if kind == "charged_stake":
				_add_light(Color(1, 0.2, 0.05), 3.0, 1.5)
		"bile", "bomblet":
			var big := kind == "bile"
			vel = dir * (24.0 if big else 9.0) + Vector3.UP * (3.5 if big else 5.0)
			gravity = 18.0
			max_bounces = 3 if big else 1
			damage = 110.0 if big else 45.0
			life = 1.7 if big else randf_range(0.5, 0.9)
			radius = 0.16 if big else 0.1
			_visual = _sphere(radius, Gore.green_mat)
			_add_light(Color(0.5, 0.9, 0.1), 1.2, 3.0)
			_spin_axis = Vector3(randf(), randf(), randf()).normalized() * 12.0
		"skull", "seeker":
			vel = dir * (34.0 if kind == "skull" else 24.0)
			damage = 70.0
			life = 6.0
			radius = 0.18
			_visual = _skull_model(1.8)
			_add_light(Color(1.0, 0.45, 0.1), 3.0, 5.0)
			_fire_trail(Color(1.0, 0.5, 0.12))
			Game.snd("scream", global_position, -6.0, 1.4, 0.2)
			if kind == "seeker":
				target = _find_target(dir)
		"saw":
			vel = dir * 34.0
			damage = 40.0
			life = 3.5
			max_bounces = 5
			radius = 0.25
			_visual = _cyl(0.26, 0.025, Game.flat_mat(Color(0.75, 0.72, 0.7), 0.0, 0.15))
			_visual.rotation.x = PI / 2
			_spin_axis = Vector3.UP * 40.0
		"bolt":
			vel = dir * 21.0
			damage = 14.0
			radius = 0.2
			_visual = _skull_model(1.6, Color(0.4, 1.0, 0.3))
			_add_light(Color(0.3, 1.0, 0.2), 2.0, 4.0)
			_fire_trail(Color(0.35, 1.0, 0.25))
		"lob":
			vel = dir
			gravity = 16.0
			damage = 24.0
			radius = 0.25
			_visual = _sphere(0.22, Gore.green_mat)
			_add_light(Color(0.5, 1.0, 0.1), 1.5, 4.0)
		"fireball":
			vel = dir * 28.0
			damage = 9.0
			radius = 0.45
			life = 3.0
			_visual = _sphere(0.35, Game.flat_mat(Color(1.0, 0.45, 0.1), 6.0, 0.5, true))
			_fire_trail(Color(1.0, 0.45, 0.1), 2.0)
		"meat":
			vel = dir
			gravity = 16.0
			damage = 26.0
			radius = 0.35
			var mi := MeshInstance3D.new()
			mi.mesh = Gore.meat_meshes.pick_random()
			mi.scale = Vector3.ONE * 3.5
			add_child(mi)
			_visual = mi
			_spin_axis = Vector3(1, 0.3, 0.2) * 8.0
			Gore.trail(self, 3.0)
		"vomit":
			vel = dir
			gravity = 14.0
			damage = 7.0
			radius = 0.2
			_visual = _sphere(0.14, Gore.green_mat)
	if vel.length() > 0.1 and _spin_axis == Vector3.ZERO:
		_face(vel)


func _cyl(r: float, h: float, m: Material) -> Node3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r * (0.4 if h > 0.5 else 1.0)
	c.height = h
	c.radial_segments = 10
	c.material = m
	mi.mesh = c
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.add_child(mi)
	mi.rotation.x = -PI / 2
	return pivot


func _sphere(r: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 6
	s.material = m
	mi.mesh = s
	add_child(mi)
	return mi


func _skull_model(scale_k: float, tint := Color(1, 1, 1)) -> Node3D:
	var sk: Node3D = Game.scene("res://assets/bm/skulls/%s.glb" % SKULLS.pick_random()).instantiate()
	add_child(sk)
	sk.scale = Vector3.ONE * scale_k
	if tint != Color(1, 1, 1):
		for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
			mi.material_overlay = Game.flat_mat(Color(tint.r, tint.g, tint.b, 0.35), 2.0, 0.5, true)
	return sk


func _add_light(c: Color, e: float, r: float) -> void:
	_light = OmniLight3D.new()
	_light.light_color = c
	_light.light_energy = e
	_light.omni_range = r
	add_child(_light)


func _fire_trail(c: Color, size := 1.0) -> void:
	_fx = CPUParticles3D.new()
	_fx.mesh = Gore.fire_quad
	_fx.amount = 30
	_fx.lifetime = 0.4
	_fx.local_coords = false
	_fx.gravity = Vector3(0, 2, 0)
	_fx.initial_velocity_max = 1.0
	_fx.scale_amount_min = 0.25 * size
	_fx.scale_amount_max = 0.6 * size
	var ramp := Gradient.new()
	ramp.set_color(0, c)
	ramp.set_color(1, Color(c.r * 0.3, c.g * 0.1, 0.0, 0.0))
	_fx.color_ramp = ramp
	add_child(_fx)
	_fx.emitting = true


func _face(v: Vector3) -> void:
	if v.length() < 0.01:
		return
	var up := Vector3.UP if absf(v.normalized().y) < 0.98 else Vector3.RIGHT
	look_at(global_position + v, up)


func _find_target(dir: Vector3) -> Node3D:
	var best: Node3D = null
	var best_score := -1.0
	for n in get_tree().get_nodes_in_group("damageable"):
		if not (n is Node3D) or not n.has_method("aim_point") or (n.has_method("is_dead") and n.is_dead()):
			continue
		var to: Vector3 = n.aim_point() - global_position
		var d := to.length()
		if d > 60.0:
			continue
		var score := to.normalized().dot(dir) - d / 120.0
		if score > best_score and to.normalized().dot(dir) > 0.3:
			best_score = score
			best = n
	return best


func _physics_process(delta: float) -> void:
	life -= delta
	if _stick_fuse >= 0.0:
		_stick_fuse -= delta
		if _stick_fuse < 0.0:
			Game.explode(global_position, 4.0, 130.0 * dmg_mult, true, 16.0)
			queue_free()
		return
	if stuck:
		if life <= 0.0:
			for e in _carry:
				if is_instance_valid(e):
					e.unpin()
			queue_free()
		return
	if life <= 0.0:
		_expire()
		return
	if kind == "seeker":
		if target == null or not is_instance_valid(target) or (target.has_method("is_dead") and target.is_dead()):
			target = _find_target(vel.normalized())
		if target:
			var want: Vector3 = (target.aim_point() - global_position).normalized() * vel.length()
			vel = vel.lerp(want, minf(3.5 * delta, 1.0))
	vel.y -= gravity * delta
	var from := global_position
	var to := from + vel * delta
	if _spin_axis != Vector3.ZERO and _visual:
		_visual.rotate(_spin_axis.normalized(), _spin_axis.length() * delta)
	elif kind in ["stake", "charged_stake", "skull", "seeker", "bolt"]:
		_face(vel)
	if not from_player and Game.player and not Game.player.dead:
		var pc := Game.player.global_position + Vector3.UP * 0.9
		var closest := Geometry3D.get_closest_point_to_segment(pc, from, to)
		if closest.distance_to(pc) < 0.55 + radius:
			global_position = closest
			_hit_player()
			return
	var mask := Game.SHOT_MASK if from_player else Game.L_WORLD
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, _exclude)
	q.collide_with_areas = from_player
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		global_position = to
		for e in _carry:
			if is_instance_valid(e):
				e.carry_to(global_position, vel)
		return
	var c: Object = hit.collider
	if c is Area3D and c.has_meta("owner"):
		_hit_flesh(hit, c)
	else:
		_hit_world(hit)


func _hit_flesh(hit: Dictionary, area: Area3D) -> void:
	var o: Object = area.get_meta("owner")
	var part: String = area.get_meta("part")
	var dir := vel.normalized()
	match kind:
		"stake", "charged_stake":
			var killed: bool = o.take_hit(part, damage * dmg_mult, hit.position, dir, {"weapon": "impaler", "sever": 2.2, "knock": 4.0})
			Game.hud.hitmarker(killed)
			_exclude.append(hit.rid)
			if killed and o.has_method("pin") and _carry.size() < 3:
				o.pin(self)
				_carry.append(o)
			if kind == "charged_stake" and not killed:
				_stick_to(hit.position, area)
				return
			global_position = hit.position
		"saw":
			var now := Time.get_ticks_msec()
			if now - int(_hit_times.get(o, 0)) > 250:
				_hit_times[o] = now
				var killed: bool = o.take_hit(part, damage * dmg_mult, hit.position, dir, {"weapon": "saw", "sever": 4.0, "knock": 2.0})
				Game.hud.hitmarker(killed)
				Game.snd("crunch", hit.position, -4.0, 1.3)
			_exclude.append(hit.rid)
			global_position = hit.position
		"skull", "seeker":
			o.take_hit(part, damage * dmg_mult, hit.position, dir, {"weapon": "skullcaster", "sever": 3.0, "knock": 8.0})
			_boom(hit.position)
		"bile", "bomblet":
			_boom(hit.position)
		_:
			queue_free()


func _hit_world(hit: Dictionary) -> void:
	var n: Vector3 = hit.normal
	match kind:
		"stake", "charged_stake":
			_stick_to(hit.position, null)
			Gore.sparks(hit.position, n, 6)
			Game.snd("impaler", hit.position, -8.0, 1.6)
		"saw":
			if bounces < max_bounces:
				bounces += 1
				vel = vel.bounce(n) * 0.95
				global_position = hit.position + n * 0.05
				Gore.sparks(hit.position, n, 10)
				Game.snd("ricochet", hit.position, -6.0, 0.8)
			else:
				Gore.sparks(hit.position, n, 14)
				queue_free()
		"bile", "bomblet":
			if bounces < max_bounces and vel.length() > 4.0:
				bounces += 1
				vel = vel.bounce(n) * 0.45
				global_position = hit.position + n * 0.05
				Game.snd("squelch", hit.position, -10.0, 1.4)
			else:
				global_position = hit.position + n * 0.1
				vel = Vector3.ZERO
				gravity = 0.0
		"skull", "seeker":
			_boom(hit.position + n * 0.2)
		"bolt", "fireball":
			Gore.fire_puff(hit.position, 0.6, 8, Color(0.4, 1.0, 0.3) if kind == "bolt" else Color(1, 0.5, 0.1))
			queue_free()
		"lob":
			_enemy_boom(hit.position + n * 0.2, 3.0)
		"meat":
			Gore.burst(hit.position, n, 25, 1.0)
			Gore.chunks(hit.position + n * 0.3, 4, 0.6)
			Game.snd("splat", hit.position, -2.0)
			queue_free()
		"vomit":
			Gore.decal(hit.position, n, randf_range(0.6, 1.2), Color(0.3, 0.45, 0.05, 0.9))
			queue_free()


func _stick_to(pos: Vector3, area: Area3D) -> void:
	stuck = true
	global_position = pos
	life = 20.0
	if _fx:
		_fx.emitting = false
	if area:
		var o := area.get_parent()
		if o:
			reparent(o)
	for e in _carry:
		if is_instance_valid(e):
			e.carry_to(global_position, vel)
	if kind == "charged_stake":
		_stick_fuse = 0.7
		Game.snd("dryfire", pos, 0.0, 0.5)


func _hit_player() -> void:
	var p := Game.player
	match kind:
		"lob":
			_enemy_boom(global_position, 3.0)
			return
		"vomit":
			p.take_damage(damage, global_position, "acid")
			Game.hud.splatter(0.3, Color(0.3, 0.45, 0.05))
		"meat":
			p.take_damage(damage, global_position)
			p.velocity += vel.normalized() * 8.0
			Game.hud.splatter(0.8)
			Game.snd("splat", global_position, 0.0)
		_:
			p.take_damage(damage, global_position, kind)
			Gore.fire_puff(global_position, 0.5, 6)
	queue_free()


func _expire() -> void:
	match kind:
		"bile", "bomblet":
			_boom(global_position)
		"skull", "seeker":
			_boom(global_position)
		_:
			queue_free()


func _boom(pos: Vector3) -> void:
	match kind:
		"bile":
			Game.explode(pos, 5.0, damage * dmg_mult, true, 14.0)
			Gore.green_burst(pos, 50, 1.2)
			for i in 4:
				var b := Projectile.new()
				b.kind = "bomblet"
				b.dmg_mult = dmg_mult
				Gore.root().add_child(b)
				b.launch(pos + Vector3.UP * 0.3, Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized())
			_puddle(pos, 3.2, 4.0)
		"bomblet":
			Game.explode(pos, 3.0, damage * dmg_mult, true, 8.0, 0.6)
			Gore.green_burst(pos, 15, 0.6)
		"skull", "seeker":
			Game.explode(pos, 4.5, 110.0 * dmg_mult, true, 15.0)
			Gore.chunks(pos, 3, 0.8, 0.06, 2.0)
	queue_free()


func _enemy_boom(pos: Vector3, r: float) -> void:
	Game.explode(pos, r, damage, false, 8.0, 0.7)
	Gore.green_burst(pos, 25, 0.8)
	queue_free()


func _puddle(pos: Vector3, r: float, t: float) -> void:
	var hit := Game.world_ray(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 3.0)
	if hit.is_empty():
		return
	Gore.decal(hit.position, hit.normal, r * 2.0, Color(0.35, 0.55, 0.05, 0.95))
	var pd := AcidPuddle.new()
	pd.radius = r
	pd.time_left = t
	Gore.root().add_child(pd)
	pd.global_position = hit.position


class AcidPuddle extends Node3D:
	var radius := 3.0
	var time_left := 4.0
	var _tick := 0.0

	func _ready() -> void:
		var p := CPUParticles3D.new()
		p.mesh = Gore.smoke_quad
		p.amount = 16
		p.lifetime = 1.5
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = radius * 0.7
		p.gravity = Vector3(0, 0.8, 0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.2
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.3, 0.6, 0.05, 0.4))
		ramp.set_color(1, Color(0.2, 0.4, 0.0, 0.0))
		p.color_ramp = ramp
		add_child(p)
		p.emitting = true

	func _physics_process(delta: float) -> void:
		time_left -= delta
		if time_left <= 0.0:
			queue_free()
			return
		_tick -= delta
		if _tick > 0.0:
			return
		_tick = 0.25
		for n in get_tree().get_nodes_in_group("damageable"):
			if n is Enemy and not n.is_dead() and n.global_position.distance_to(global_position) < radius:
				n.take_hit("", 6.0, n.global_position + Vector3.UP, Vector3.UP, {"weapon": "acid", "sever": 0.2})
