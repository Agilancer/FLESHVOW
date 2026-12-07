class_name FlyingSkull
extends Node3D
## A burning skull from Bellmourn's ossuaries. It circles, it screams, then it dives at your face.

var hp := 22.0
var awake := false
var dead := false
var _vel := Vector3.ZERO
var _state := "drift"
var _t := 0.0
var _wob := 0.0
var _model: Node3D
var _light: OmniLight3D
var _scream_cd := 0.0


static func spawn(pos: Vector3) -> FlyingSkull:
	var s := FlyingSkull.new()
	Gore.root().add_child(s)
	s.global_position = pos
	return s


func _ready() -> void:
	add_to_group("damageable")
	add_to_group("enemies")
	Game.total_enemies += 1
	_wob = randf() * TAU
	_model = Game.scene("res://assets/bm/skulls/skull_0%d.glb" % randi_range(1, 8)).instantiate()
	_model.scale = Vector3.ONE * 3.2
	add_child(_model)
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = Game.flat_mat(Color(1.0, 0.35, 0.05, 0.25), 2.0, 0.5, true)
	var f := CPUParticles3D.new()
	f.mesh = Gore.fire_quad
	f.amount = 26
	f.lifetime = 0.5
	f.local_coords = false
	f.gravity = Vector3(0, 3, 0)
	f.initial_velocity_max = 0.6
	f.scale_amount_min = 0.3
	f.scale_amount_max = 0.7
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 0.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.6, 0.15))
	ramp.set_color(1, Color(0.4, 0.05, 0.0, 0.0))
	f.color_ramp = ramp
	add_child(f)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.45, 0.1)
	_light.light_energy = 1.6
	_light.omni_range = 5.0
	add_child(_light)
	var area := Area3D.new()
	area.collision_layer = Game.L_HITBOX
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("owner", self)
	area.set_meta("part", "head")
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.42
	cs.shape = sh
	area.add_child(cs)
	add_child(area)


func is_dead() -> bool:
	return dead


func aim_point() -> Vector3:
	return global_position


func wake() -> void:
	awake = true


func _physics_process(delta: float) -> void:
	if dead:
		return
	var p := Game.player
	if p == null:
		return
	_t += delta
	_scream_cd -= delta
	var target := p.global_position + Vector3.UP * 1.5
	var to := target - global_position
	var dist := to.length()
	if not awake:
		if dist < 28.0 and Game.world_ray(global_position, target).is_empty():
			awake = true
		_model.position.y = sin(_t * 2.0 + _wob) * 0.15
		return
	match _state:
		"drift":
			var side := to.normalized().cross(Vector3.UP) * sin(_t * 1.3 + _wob) * 5.0
			var want := (to.normalized() * 8.0 + side + Vector3.UP * sin(_t * 2.1 + _wob) * 2.0)
			if dist < 7.0:
				want = side * 1.5 - to.normalized() * 2.0
			_vel = _vel.lerp(want, minf(2.0 * delta, 1.0))
			if dist < 10.0 and _t > 1.0 and randf() < delta * 0.9:
				_state = "windup"
				_t = 0.0
				Game.snd("scream", global_position, 2.0, randf_range(1.2, 1.6))
		"windup":
			_vel = _vel.lerp(-to.normalized() * 2.0, minf(5.0 * delta, 1.0))
			_model.position = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.06
			if _t > 0.45:
				_state = "dive"
				_t = 0.0
				_vel = to.normalized() * 19.0
		"dive":
			_vel = _vel.lerp(to.normalized() * 19.0, minf(1.5 * delta, 1.0))
			if _t > 1.6:
				_state = "drift"
				_t = 0.0
	if dist < 1.3:
		p.take_damage(14.0, global_position)
		Game.hud.splatter(0.3, Color(0.6, 0.2, 0.0))
		_die(true)
		return
	var next := global_position + _vel * delta
	var hit := Game.world_ray(global_position, next)
	if hit:
		_vel = _vel.bounce(hit.normal) * 0.6
		if _state == "dive":
			_state = "drift"
	else:
		global_position = next
	if _vel.length() > 0.5:
		look_at(global_position + _vel, Vector3.UP)


func take_hit(_part: String, dmg: float, pos: Vector3, _dir: Vector3, _src: Dictionary) -> bool:
	if dead:
		return false
	awake = true
	hp -= dmg
	Gore.sparks(pos, -_dir, 4)
	if hp <= 0.0:
		_die(false)
		return true
	return false


func take_explosion(center: Vector3, radius: float, damage: float, _knock: float) -> void:
	var d := global_position.distance_to(center)
	if d < radius:
		take_hit("", damage * (1.0 - d / radius), global_position, (global_position - center).normalized(), {})


func yank(_to: Vector3) -> bool:
	return false


func _die(exploded: bool) -> void:
	dead = true
	remove_from_group("damageable")
	remove_from_group("enemies")
	Game.enemy_killed(self)
	Gore.fire_puff(global_position, 1.0, 16)
	for i in 6:
		Gore.meat(global_position, Vector3(randf_range(-5, 5), randf_range(1, 6), randf_range(-5, 5)), randf_range(0.04, 0.08), true)
	Game.snd("small_boom" if exploded else "bone_snap", global_position, 0.0, 1.3)
	if exploded:
		Game.explode(global_position, 2.5, 6.0, false, 4.0, 0.4)
	queue_free()
