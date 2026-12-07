class_name Player
extends CharacterBody3D
## Boomer-shooter player: fast Quake-style movement, dash charges, ledge mantling,
## climbable chains, jump pads, a meat-hook grapple, a boot, and a lot of hit points to lose.

const MAX_SPEED := 9.5
const GROUND_ACCEL := 12.0
const AIR_ACCEL := 5.0
const FRICTION := 8.0
const STOP_SPEED := 3.0
const JUMP_V := 7.4
const GRAVITY := 22.0
const DASH_SPEED := 26.0
const DASH_TIME := 0.16
const DASH_RECHARGE := 1.0
const MOUSE_SENS := 0.0025
const HOOK_RANGE := 42.0
const HOOK_PULL := 30.0

var hp := 100.0
var armor := 0.0
var dead := false
var won := false
var frenzy := 0.0
var checkpoint := Transform3D.IDENTITY
var climb_zones := 0
var toxic_zones := 0
var grabbed_by: Node3D = null
var hook_point := Vector3.ZERO
var hooking := false
var hook_target: Node3D = null

var head: Node3D
var camera: Camera3D
var weapons: WeaponSystem
var hud: Hud

var _dash_left := 0.0
var _dash_dir := Vector3.ZERO
var _dash_charges := 2.0
var _coyote := 0.0
var _air_jumps := 1
var _jump_buffer := 0.0
var _launched := 0.0
var _mantle_t := -1.0
var _mantle_from := Vector3.ZERO
var _mantle_to := Vector3.ZERO
var _trauma := 0.0
var _shake_t := 0.0
var _bob_t := 0.0
var _step_dist := 0.0
var _land_dip := 0.0
var _prev_air_vy := 0.0
var _view_kick := 0.0
var _kick_cd := 0.0
var _hook_cd := 0.0
var _hurt_snd_cd := 0.0
var _heartbeat_cd := 0.0
var _hook_line: MeshInstance3D
var _mouse_delta := Vector2.ZERO
var _was_on_floor := true
var _fall_respawn := false


func _ready() -> void:
	Game.player = self
	add_to_group("player")
	collision_layer = Game.L_PLAYER
	collision_mask = Game.L_WORLD | Game.L_ENEMY
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50)
	_setup_inputs()

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)

	head = Node3D.new()
	head.position.y = 1.62
	add_child(head)
	camera = Camera3D.new()
	camera.fov = 92.0
	camera.near = 0.04
	camera.far = 600.0
	camera.cull_mask = 0xFFFFF & ~2
	head.add_child(camera)
	camera.current = true
	var lantern := OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.78, 0.58)
	lantern.light_energy = 1.1
	lantern.omni_range = 11.0
	lantern.omni_attenuation = 1.7
	lantern.light_cull_mask = 0xFFFFF & ~2
	lantern.light_volumetric_fog_energy = 0.0
	lantern.position = Vector3(0.3, 0.25, 0.2)
	head.add_child(lantern)

	hud = Hud.new()
	add_child(hud)
	Game.hud = hud

	weapons = WeaponSystem.new()
	camera.add_child(weapons)

	_hook_line = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025
	cyl.bottom_radius = 0.025
	cyl.height = 1.0
	cyl.radial_segments = 6
	cyl.material = Game.flat_mat(Color(0.35, 0.3, 0.28), 0.0, 0.3)
	_hook_line.mesh = cyl
	_hook_line.visible = false
	_hook_line.top_level = true
	add_child(_hook_line)

	checkpoint = global_transform
	hud.update_health(hp, armor)


func _setup_inputs() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "dash": [KEY_SHIFT], "hook": [KEY_E], "kick": [KEY_F],
		"last_weapon": [KEY_Q], "restart": [KEY_R],
		"w1": [KEY_1], "w2": [KEY_2], "w3": [KEY_3], "w4": [KEY_4], "w5": [KEY_5], "w6": [KEY_6], "w7": [KEY_7],
	}
	for action: String in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k: Key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	var buttons := {"shoot": MOUSE_BUTTON_LEFT, "alt_fire": MOUSE_BUTTON_RIGHT, "next_weapon": MOUSE_BUTTON_WHEEL_DOWN, "prev_weapon": MOUSE_BUTTON_WHEEL_UP, "hook_mouse": MOUSE_BUTTON_MIDDLE}
	for action: String in buttons:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var mb := InputEventMouseButton.new()
		mb.button_index = buttons[action]
		InputMap.action_add_event(action, mb)


## Web fallback: embedded pages (iframes, previews) may refuse pointer lock. Then we play
## with a free cursor and still read relative motion, rather than being stuck at the menu.
var _free_mouse := false


func engaged() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or _free_mouse


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and engaged() and not dead:
		rotate_y(-event.relative.x * MOUSE_SENS)
		head.rotate_x(-event.relative.y * MOUSE_SENS)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-89.0), deg_to_rad(89.0))
		_mouse_delta += event.relative
	elif event.is_action_pressed("ui_cancel"):
		_free_mouse = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and not engaged():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		if OS.has_feature("web"):
			get_tree().create_timer(1.0, true, false, true).timeout.connect(func():
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					_free_mouse = true
					Game.message("Pointer lock unavailable here: open the game in its own tab for full mouselook", Color(0.8, 0.6, 0.4), 6.0))
	elif event.is_action_pressed("restart") and (dead or won):
		if won or Game.mode == "horde":
			Game.skip_title = true
			Engine.time_scale = 1.0
			get_tree().reload_current_scene()
		else:
			respawn()


## Look from a finger drag (already scaled to radians by the touch layer).
func touch_look(rad: Vector2) -> void:
	rotate_y(-rad.x)
	head.rotate_x(-rad.y)
	head.rotation.x = clampf(head.rotation.x, deg_to_rad(-89.0), deg_to_rad(89.0))
	_mouse_delta += rad / MOUSE_SENS * 0.6


func captured() -> bool:
	return engaged() and not dead and not won


# ------------------------------------------------------------------ movement
func _physics_process(delta: float) -> void:
	_kick_cd = maxf(_kick_cd - delta, 0.0)
	_hook_cd = maxf(_hook_cd - delta, 0.0)
	_hurt_snd_cd = maxf(_hurt_snd_cd - delta, 0.0)
	_launched = maxf(_launched - delta, 0.0)
	_dash_charges = minf(_dash_charges + delta / DASH_RECHARGE, 2.0)
	if frenzy > 0.0:
		frenzy = maxf(frenzy - delta, 0.0)
		hud.set_frenzy(frenzy)
	if hp > 100.0:
		hp = maxf(100.0, hp - delta)
		hud.update_health(hp, armor)
	if dead or won:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		_camera_fx(delta)
		return

	if _mantle_t >= 0.0:
		_mantle_t += delta / 0.26
		var t := minf(_mantle_t, 1.0)
		var p := _mantle_from.lerp(_mantle_to, t)
		p.y = lerpf(_mantle_from.y, _mantle_to.y, sin(t * PI * 0.5))
		global_position = p
		if t >= 1.0:
			_mantle_t = -1.0
			velocity = -global_basis.z * 4.0
		_camera_fx(delta)
		return

	if is_instance_valid(grabbed_by):
		global_position = global_position.lerp(grabbed_by.global_position + Vector3.DOWN * 2.2, minf(12.0 * delta, 1.0))
		velocity = Vector3.ZERO
		_camera_fx(delta)
		weapons.tick(delta, captured())
		return
	grabbed_by = null

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if captured() else Vector2.ZERO
	var wish := (global_basis * Vector3(input.x, 0.0, input.y))
	wish.y = 0.0
	wish = wish.normalized()
	var on_floor := is_on_floor() and _launched <= 0.0
	var speed_cap := MAX_SPEED * (0.62 if toxic_zones > 0 and global_position.y < Game.level.toxic_height(global_position) + 0.3 else 1.0)

	if on_floor:
		_coyote = 0.12
		_air_jumps = 1
		if not _was_on_floor:
			_landed(-_prev_air_vy)
	else:
		_coyote -= delta
		_prev_air_vy = velocity.y
	_was_on_floor = on_floor
	if captured() and Input.is_action_just_pressed("jump"):
		_jump_buffer = 0.14
	else:
		_jump_buffer -= delta

	# hook
	if captured() and (Input.is_action_just_pressed("hook") or Input.is_action_just_pressed("hook_mouse")):
		if hooking:
			_release_hook()
		elif _hook_cd <= 0.0:
			_fire_hook()
	if captured() and Input.is_action_just_pressed("kick") and _kick_cd <= 0.0:
		_kick()

	# dash
	if captured() and Input.is_action_just_pressed("dash") and _dash_charges >= 1.0:
		_dash_charges -= 1.0
		var look := -global_basis.z
		look.y = 0
		_dash_dir = wish if wish != Vector3.ZERO else look.normalized()
		_dash_left = DASH_TIME
		Game.snd2d("pad", -14.0, 1.8)
		hud.set_dash(_dash_charges)
		Gore.dust(global_position + Vector3.UP * 0.15, (-_dash_dir + Vector3.UP * 0.4).normalized())
		Gore.dust(global_position + Vector3.UP * 0.6 - _dash_dir * 0.5, -_dash_dir)

	if hooking:
		_hook_physics(delta)
	elif _dash_left > 0.0:
		_dash_left -= delta
		velocity.x = _dash_dir.x * DASH_SPEED
		velocity.z = _dash_dir.z * DASH_SPEED
		velocity.y = maxf(velocity.y, 0.0) if not on_floor else velocity.y
		if _dash_left <= 0.0:
			var keep := maxf(MAX_SPEED * 1.15, 0.0)
			velocity.x = _dash_dir.x * keep
			velocity.z = _dash_dir.z * keep
	else:
		if on_floor:
			_friction(delta)
			_accelerate(wish, speed_cap, GROUND_ACCEL, delta)
		else:
			_accelerate(wish, speed_cap, AIR_ACCEL, delta)
			velocity.y -= GRAVITY * delta

	# jumping
	if _jump_buffer > 0.0 and (_coyote > 0.0 or climb_zones > 0):
		velocity.y = JUMP_V
		_jump_buffer = 0.0
		_coyote = 0.0
		_launched = 0.08
		Game.snd2d("stone_jump", -16.0)
	elif captured() and Input.is_action_just_pressed("jump") and _air_jumps > 0 and _coyote <= 0.0 and climb_zones == 0 and not hooking:
		# blood-kick double jump: also lets you redirect mid-air
		_air_jumps -= 1
		_jump_buffer = 0.0
		velocity.y = maxf(velocity.y, JUMP_V * 0.95)
		if wish != Vector3.ZERO:
			var hs := Vector2(velocity.x, velocity.z).length()
			velocity.x = wish.x * maxf(hs, MAX_SPEED * 0.8)
			velocity.z = wish.z * maxf(hs, MAX_SPEED * 0.8)
		_launched = 0.08
		Game.snd2d("pad", -14.0, 2.2)
		Gore.mist(global_position + Vector3.UP * 0.1, 0.5, 6)

	# climbing chains
	if climb_zones > 0 and not hooking:
		var fwd := input.y < -0.1
		var back := input.y > 0.1
		if fwd:
			velocity.y = 6.0
		elif back:
			velocity.y = -5.0
		elif not on_floor:
			velocity.y = maxf(velocity.y, -1.0)

	move_and_slide()

	if not on_floor and velocity.y < 3.0 and input.y < -0.2 and not hooking:
		_try_mantle()
	if on_floor and input != Vector2.ZERO:
		_step_dist += Vector2(velocity.x, velocity.z).length() * delta
		if _step_dist > 2.4:
			_step_dist = 0.0
			Game.snd2d("wade" if toxic_zones > 0 else "step", -20.0, 1.0, 0.15)

	if global_position.y < Game.level.kill_height(global_position):
		_fell()

	_camera_fx(delta)
	weapons.tick(delta, captured())
	_mouse_delta = Vector2.ZERO


func _friction(delta: float) -> void:
	var v := Vector2(velocity.x, velocity.z)
	var sp := v.length()
	if sp < 0.01:
		return
	var drop := maxf(sp, STOP_SPEED) * FRICTION * delta
	var ns := maxf(sp - drop, 0.0) / sp
	velocity.x *= ns
	velocity.z *= ns


func _accelerate(wish: Vector3, wish_speed: float, accel: float, delta: float) -> void:
	if wish == Vector3.ZERO:
		return
	var cur := Vector3(velocity.x, 0, velocity.z).dot(wish)
	var add := wish_speed - cur
	if add <= 0.0:
		return
	var acc := minf(accel * wish_speed * delta, add)
	velocity.x += wish.x * acc
	velocity.z += wish.z * acc


func _landed(fall_speed: float) -> void:
	if fall_speed > 6.0:
		_land_dip = clampf(fall_speed * 0.012, 0.0, 0.28)
		Game.snd2d("stone_land", -10.0 + minf(fall_speed * 0.3, 8.0))


func _try_mantle() -> void:
	var fwd := -global_basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var chest := global_position + Vector3.UP * 1.0
	var wall := Game.world_ray(chest, chest + fwd * 0.9)
	if wall.is_empty() or absf(wall.normal.y) > 0.3:
		return
	var probe := global_position + fwd * 0.85 + Vector3.UP * 2.6
	var top := Game.world_ray(probe, probe + Vector3.DOWN * 2.3)
	if top.is_empty() or top.normal.y < 0.7:
		return
	var h: float = top.position.y - global_position.y
	if h < 0.4 or h > 2.4:
		return
	var head_clear := Game.world_ray(top.position + Vector3.UP * 0.1, top.position + Vector3.UP * 1.9)
	if not head_clear.is_empty():
		return
	_mantle_from = global_position
	_mantle_to = top.position + fwd * 0.35 + Vector3.UP * 0.05
	_mantle_t = 0.0
	velocity = Vector3.ZERO
	Game.snd2d("stone_jump", -12.0, 0.8)


func launch(v: Vector3) -> void:
	velocity = v
	_launched = 0.35
	_release_hook()
	_dash_charges = 2.0
	hud.set_dash(_dash_charges)


# ------------------------------------------------------------------ hook & boot
func _fire_hook() -> void:
	var from := camera.global_position
	var to := from - camera.global_basis.z * HOOK_RANGE
	var hit := Game.shot(from, to, [get_rid()])
	_hook_cd = 0.35
	Game.snd2d("hook", -6.0)
	if hit.is_empty():
		_flash_line(to, 0.12)
		return
	var c: Object = hit.collider
	if c is Area3D and c.has_meta("owner"):
		var o: Object = c.get_meta("owner")
		if o.has_method("yank") and o.yank(global_position):
			_flash_line(hit.position, 0.2)
			return
		hook_target = o as Node3D
	hook_point = hit.position
	hooking = true
	_launched = 0.2


func _hook_physics(delta: float) -> void:
	var anchor := hook_point
	if is_instance_valid(hook_target):
		anchor = hook_target.global_position + Vector3.UP * 1.2
	var to := anchor - (global_position + Vector3.UP * 1.0)
	if to.length() < 1.8 or (captured() and Input.is_action_just_pressed("jump")):
		if captured() and Input.is_action_just_pressed("jump"):
			velocity.y = maxf(velocity.y, JUMP_V)
		_release_hook()
		return
	velocity = velocity.lerp(to.normalized() * HOOK_PULL, minf(8.0 * delta, 1.0))
	_hook_line.visible = true
	_draw_line(weapons.muzzle_world(), anchor)


func _release_hook() -> void:
	hooking = false
	hook_target = null
	_hook_line.visible = false


func _flash_line(to: Vector3, t: float) -> void:
	_hook_line.visible = true
	_draw_line(weapons.muzzle_world(), to)
	get_tree().create_timer(t).timeout.connect(func():
		if not hooking:
			_hook_line.visible = false)


func _draw_line(a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	if len < 0.01:
		return
	var dir := (b - a) / len
	var x := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(dir)
	_hook_line.global_transform = Transform3D(Basis(x, dir * len, z), (a + b) * 0.5)


func _kick() -> void:
	_kick_cd = 0.55
	_view_kick += 0.06
	Game.snd2d("kick", -4.0)
	var fwd := -camera.global_basis.z
	var hit_any := false
	for n in get_tree().get_nodes_in_group("damageable"):
		if not (n is Node3D) or not n.has_method("take_hit"):
			continue
		var to: Vector3 = (n.global_position + Vector3.UP * 0.9) - camera.global_position
		if to.length() < 2.6 and to.normalized().dot(fwd) > 0.45:
			n.take_hit("kick", 40.0 * damage_mult(), n.global_position + Vector3.UP, fwd, {"weapon": "boot", "knock": 15.0, "sever": 1.5})
			hit_any = true
	if hit_any:
		Game.snd2d("crunch", -2.0)
		add_trauma(0.25)


func damage_mult() -> float:
	return 3.0 if frenzy > 0.0 else 1.0


# ------------------------------------------------------------------ health
func take_damage(amount: float, from: Vector3 = Vector3.INF, kind := "") -> void:
	if dead or won or amount <= 0.0:
		return
	var absorbed := minf(armor, amount * 0.66)
	armor -= absorbed
	hp -= amount - absorbed
	add_trauma(clampf(amount / 40.0, 0.12, 0.6))
	hud.update_health(hp, armor)
	var ang := 0.0
	if from != Vector3.INF:
		var to := (from - global_position)
		to = global_basis.inverse() * to
		ang = atan2(to.x, -to.z)
	hud.hurt(amount, ang if from != Vector3.INF else INF)
	if _hurt_snd_cd <= 0.0:
		_hurt_snd_cd = 0.3
		Game.snd2d("crunch_quick", -6.0, 0.7)
	if hp <= 0.0:
		_die()


func take_explosion(pos: Vector3, radius: float, damage: float, knock: float, self_inflicted: bool) -> void:
	var c := global_position + Vector3.UP * 0.9
	var d := c.distance_to(pos)
	if d > radius:
		return
	var f := 1.0 - d / radius
	var dir := (c - pos).normalized() if d > 0.05 else Vector3.UP
	velocity += dir * knock * 1.15 * f + Vector3.UP * knock * 0.35 * f
	_launched = 0.15
	take_damage(damage * f * (0.35 if self_inflicted else 1.0), pos)


func heal(amount: float, cap := 100.0) -> bool:
	if hp >= cap:
		return false
	hp = minf(hp + amount, cap)
	hud.update_health(hp, armor)
	return true


func add_armor(amount: float, cap := 200.0) -> bool:
	if armor >= cap:
		return false
	armor = minf(armor + amount, cap)
	hud.update_health(hp, armor)
	return true


func _die() -> void:
	dead = true
	Game.deaths += 1
	hp = 0.0
	_release_hook()
	grabbed_by = null
	Game.snd2d("gurgle", 0.0, 0.8)
	Gore.burst(global_position + Vector3.UP, Vector3.UP, 60, 1.4)
	hud.death_screen(true)


func respawn() -> void:
	dead = false
	hp = 100.0
	armor = maxf(armor, 25.0)
	global_transform = checkpoint
	velocity = Vector3.ZERO
	head.rotation = Vector3.ZERO
	hud.death_screen(false)
	hud.update_health(hp, armor)
	Game.level.on_player_respawn()


func _fell() -> void:
	Game.snd2d("gurgle", -4.0, 1.3)
	take_damage(25.0)
	if not dead:
		global_transform = checkpoint
		velocity = Vector3.ZERO
		_release_hook()
		hud.callout("THE ABYSS SPAT YOU BACK", Color(0.8, 0.7, 0.6))


func set_checkpoint(xf: Transform3D) -> void:
	checkpoint = xf


func add_trauma(t: float) -> void:
	_trauma = clampf(_trauma + t, 0.0, 1.0)


func kick_view(amount: float) -> void:
	_view_kick += amount


func _camera_fx(delta: float) -> void:
	_trauma = maxf(_trauma - delta * 1.6, 0.0)
	_shake_t += delta * 30.0
	var s := _trauma * _trauma
	var hv := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hv > 1.0:
		_bob_t += delta * hv * 0.9
	_land_dip = move_toward(_land_dip, 0.0, delta * 0.9)
	_view_kick = move_toward(_view_kick, 0.0, delta * 0.6)
	var bob := sin(_bob_t * 2.0) * 0.045 * clampf(hv / MAX_SPEED, 0.0, 1.0)
	head.position.y = (0.35 if dead else 1.62) + bob - _land_dip
	camera.rotation = Vector3(
		sin(_shake_t * 1.3) * 0.06 * s + _view_kick,
		sin(_shake_t * 1.7 + 1.0) * 0.06 * s,
		sin(_shake_t * 0.9 + 2.0) * 0.08 * s + (0.5 if dead else 0.0))
	var target_fov := 92.0 + (10.0 if _dash_left > 0.0 or hooking else 0.0)
	camera.fov = lerpf(camera.fov, target_fov, minf(10.0 * delta, 1.0))
	if hp < 30.0 and not dead:
		_heartbeat_cd -= delta
		if _heartbeat_cd <= 0.0:
			_heartbeat_cd = 0.9
			Game.snd2d("heartbeat", -4.0)


func mouse_delta() -> Vector2:
	return _mouse_delta


func moving_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()
