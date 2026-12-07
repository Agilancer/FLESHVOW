class_name Props
## Level furniture: jump pads, hazards, climbable chains, triggers, torches, arena gates.


static func ballistic(from: Vector3, to: Vector3, apex_y: float, g: float) -> Vector3:
	var up := maxf(apex_y - from.y, 0.5)
	var vy := sqrt(2.0 * g * up)
	var t := vy / g + sqrt(2.0 * maxf(apex_y - to.y, 0.1) / g)
	var h := Vector3(to.x - from.x, 0.0, to.z - from.z)
	return h / t + Vector3.UP * vy


class JumpPad extends Area3D:
	var target := Vector3.ZERO
	var apex := 0.0
	var _ring: MeshInstance3D
	var _t := 0.0
	var _cool := 0.0

	func _ready() -> void:
		collision_layer = Game.L_TRIGGER
		collision_mask = Game.L_PLAYER
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 1.3
		sh.height = 1.0
		cs.shape = sh
		cs.position.y = 0.5
		add_child(cs)
		var base := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.5
		cm.bottom_radius = 1.7
		cm.height = 0.25
		cm.material = Game.mat("rust_1", 2.0, Color(0.5, 0.45, 0.4), 0.5)
		base.mesh = cm
		base.position.y = 0.12
		add_child(base)
		_ring = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.9
		tm.outer_radius = 1.2
		tm.material = Game.flat_mat(Color(1.0, 0.25, 0.05), 5.0, 0.4, true)
		_ring.mesh = tm
		_ring.position.y = 0.3
		add_child(_ring)
		var p := CPUParticles3D.new()
		p.mesh = Gore.fire_quad
		p.amount = 20
		p.lifetime = 0.9
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_radius = 1.0
		p.emission_ring_inner_radius = 0.8
		p.emission_ring_height = 0.1
		p.emission_ring_axis = Vector3.UP
		p.direction = Vector3.UP
		p.spread = 5.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 5.0
		p.scale_amount_min = 0.15
		p.scale_amount_max = 0.35
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1, 0.4, 0.1, 1))
		ramp.set_color(1, Color(0.5, 0.05, 0.0, 0))
		p.color_ramp = ramp
		add_child(p)
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.35, 0.1)
		l.light_energy = 2.0
		l.omni_range = 5.0
		l.position.y = 1.0
		add_child(l)
		body_entered.connect(_on_body)

	func _process(delta: float) -> void:
		_t += delta
		_cool -= delta
		_ring.position.y = 0.3 + fmod(_t * 1.5, 1.0) * 0.5
		_ring.scale = Vector3.ONE * (1.0 - fmod(_t * 1.5, 1.0) * 0.3)

	func _on_body(b: Node) -> void:
		if b is Player and _cool <= 0.0:
			_cool = 0.4
			var v := Props.ballistic(b.global_position, target, apex, Player.GRAVITY)
			b.launch(v)
			Game.snd2d("pad", -2.0)
			Game.snd("fireball", global_position, -4.0, 0.6)


class Hazard extends Area3D:
	var kind := "toxic"   # toxic | lava | blood
	var dps := 6.0
	var surface_y := 0.0
	var _player_in := false
	var _tick := 0.0
	var _enemies: Array = []

	func setup(size: Vector3) -> void:
		collision_layer = Game.L_TRIGGER
		collision_mask = Game.L_PLAYER | Game.L_ENEMY
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		add_child(cs)
		body_entered.connect(func(b):
			if b is Player:
				_player_in = true
				if kind == "toxic":
					b.toxic_zones += 1
			elif b is Enemy:
				_enemies.append(b))
		body_exited.connect(func(b):
			if b is Player:
				_player_in = false
				if kind == "toxic":
					b.toxic_zones = maxi(b.toxic_zones - 1, 0)
			elif b is Enemy:
				_enemies.erase(b))

	func _physics_process(delta: float) -> void:
		_tick -= delta
		if _tick > 0.0:
			return
		_tick = 0.25
		var p := Game.player
		if _player_in and p and not p.dead and p.global_position.y < surface_y + 0.2:
			p.take_damage(dps * 0.25, Vector3.INF, kind)
			if kind == "lava":
				p.velocity.y = maxf(p.velocity.y, 7.5)
				Game.hud.splatter(0.2, Color(1.0, 0.4, 0.0))
				Gore.fire_puff(p.global_position, 0.8, 6)
			elif kind == "toxic" and randf() < 0.12:
				Game.hud.splatter(0.05, Color(0.3, 0.45, 0.05))
		for e in _enemies.duplicate():
			if not is_instance_valid(e):
				_enemies.erase(e)
				continue
			if e.global_position.y < surface_y + 0.3:
				if kind == "lava":
					e.melt()
				elif not e.is_dead() and e.def_id != "bloater" and e.def_id != "bloater_armored":
					e.take_hit("", dps * 0.25, e.global_position, Vector3.UP, {"weapon": "acid", "sever": 0.0})


class ClimbZone extends Area3D:
	func setup(size: Vector3) -> void:
		collision_layer = Game.L_TRIGGER
		collision_mask = Game.L_PLAYER
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		add_child(cs)
		body_entered.connect(func(b):
			if b is Player:
				b.climb_zones += 1)
		body_exited.connect(func(b):
			if b is Player:
				b.climb_zones = maxi(b.climb_zones - 1, 0))


class Trigger extends Area3D:
	var callback: Callable
	var once := true
	var _fired := false

	func setup(size: Vector3, cb: Callable) -> void:
		callback = cb
		collision_layer = Game.L_TRIGGER
		collision_mask = Game.L_PLAYER
		monitorable = false
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		add_child(cs)
		body_entered.connect(func(b):
			if b is Player and not (once and _fired):
				_fired = true
				callback.call())


class Torch extends Node3D:
	var color := Color(1.0, 0.5, 0.18)
	var energy := 2.2
	var light_range := 9.0
	var shadows := false
	var _light: OmniLight3D
	var _t := 0.0

	func _ready() -> void:
		_t = randf() * 100.0
		_light = OmniLight3D.new()
		_light.light_color = color
		_light.light_energy = energy
		_light.omni_range = light_range
		_light.omni_attenuation = 1.0
		_light.shadow_enabled = shadows
		_light.position.y = 0.4
		add_child(_light)
		var p := CPUParticles3D.new()
		p.mesh = Gore.fire_quad
		p.amount = 14
		p.lifetime = 0.55
		p.gravity = Vector3(0, 2.5, 0)
		p.initial_velocity_max = 0.4
		p.scale_amount_min = 0.18
		p.scale_amount_max = 0.42
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.08
		var ramp := Gradient.new()
		ramp.set_color(0, Color(color.r, color.g * 1.1, color.b, 1))
		ramp.set_color(1, Color(color.r * 0.4, 0.0, 0.0, 0))
		p.color_ramp = ramp
		add_child(p)

	func _process(delta: float) -> void:
		_t += delta
		_light.light_energy = energy * (0.82 + 0.12 * sin(_t * 13.0) + 0.08 * sin(_t * 29.0 + 1.3))


class Barrier extends StaticBody3D:
	var open_y := -8.0
	var closed_y := 0.0
	var _mesh: MeshInstance3D

	func setup(size: Vector3, m: Material) -> void:
		collision_layer = Game.L_WORLD
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		add_child(cs)
		# portcullis: iron bars, cross straps and spiked feet
		var along_x := size.x >= size.z
		var width := size.x if along_x else size.z
		var axis := Vector3.RIGHT if along_x else Vector3.BACK
		var n := maxi(int(width / 0.5), 2)
		var bar := CylinderMesh.new()
		bar.top_radius = 0.06
		bar.bottom_radius = 0.06
		bar.height = size.y
		bar.radial_segments = 8
		bar.material = m
		var spike := CylinderMesh.new()
		spike.top_radius = 0.0
		spike.bottom_radius = 0.075
		spike.height = 0.4
		spike.radial_segments = 6
		spike.material = m
		for i in n + 1:
			var off := axis * (-width * 0.5 + width * i / n)
			var b := MeshInstance3D.new()
			b.mesh = bar
			b.position = off
			add_child(b)
			var sp := MeshInstance3D.new()
			sp.mesh = spike
			sp.position = off + Vector3.DOWN * (size.y * 0.5 + 0.15)
			sp.rotation.x = PI
			add_child(sp)
		var strap := BoxMesh.new()
		strap.size = Vector3(width + 0.2, 0.16, 0.14) if along_x else Vector3(0.14, 0.16, width + 0.2)
		strap.material = m
		for fy in [-0.36, 0.0, 0.36, 0.48]:
			var st := MeshInstance3D.new()
			st.mesh = strap
			st.position = Vector3.UP * size.y * fy
			add_child(st)
		_mesh = null

	func set_open(open: bool, instant := false) -> void:
		var y := open_y if open else closed_y
		if instant:
			position.y = y
			return
		Game.snd("portcullis_gate", global_position, 2.0)
		var tw := create_tween()
		tw.tween_property(self, "position:y", y, 1.6).set_trans(Tween.TRANS_QUAD)
