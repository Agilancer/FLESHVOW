class_name WeaponSystem
extends Node3D
## Seven vectorclad guns, each with a primary and an alternate fire.
## Viewmodels render through an overlay camera so they never clip into walls.

const DEFS := {
	"chewer": {"name": "GRISTLE CHEWER", "slot": 1, "src": "brown", "node": "machineGun", "len": 0.66,
		"ammo": "bullets", "rate": 0.085, "dmg": 11.0, "pellets": 1, "spread": 1.3, "sever": 1.0, "snd": "mg", "vol": -6.0,
		"recoil": 0.006, "alt": "saw", "alt_use": 8, "alt_rate": 0.65,
		"desc": "LMB chew  |  RMB ricocheting bone-saw"},
	"scatter": {"name": "CHARNEL SCATTERGUN", "slot": 2, "src": "white", "node": "shotgun", "len": 0.62,
		"ammo": "shells", "rate": 0.95, "dmg": 9.0, "pellets": 12, "spread": 5.5, "sever": 1.6, "knock": 10.0, "snd": "shotgun", "vol": -1.0,
		"recoil": 0.07, "alt": "slug", "alt_use": 2, "alt_rate": 1.2,
		"desc": "LMB scatter  |  RMB piercing bone-slug"},
	"grinder": {"name": "THE MEAT GRINDER", "slot": 3, "src": "white", "node": "vulcanPod", "len": 0.6,
		"ammo": "bullets", "rate": 0.038, "dmg": 8.5, "pellets": 1, "spread": 2.6, "sever": 1.35, "snd": "vulcan", "vol": -8.0,
		"recoil": 0.004, "alt": "spin", "alt_use": 0, "alt_rate": 0.1,
		"desc": "LMB grind  |  RMB keep the barrels screaming"},
	"impaler": {"name": "THE IMPALER", "slot": 4, "src": "brown", "node": "beamRifle", "len": 0.74, "shade": 0.55,
		"ammo": "stakes", "rate": 0.7, "proj": "stake", "snd": "impaler", "vol": -2.0,
		"recoil": 0.05, "alt": "charged", "alt_use": 2, "alt_rate": 1.1,
		"desc": "LMB stake (pins corpses to walls)  |  RMB blasting stake"},
	"mortar": {"name": "BILE MORTAR", "slot": 5, "src": "heavy", "node": "grenade", "len": 0.58,
		"ammo": "bombs", "rate": 0.8, "proj": "bile", "snd": "mortar", "vol": -2.0,
		"recoil": 0.06, "alt": "cluster", "alt_use": 3, "alt_rate": 1.3,
		"desc": "LMB bile bomb (splits)  |  RMB three at once"},
	"skullcaster": {"name": "SKULLCASTER", "slot": 6, "src": "white", "node": "bazooka", "len": 0.82,
		"ammo": "rockets", "rate": 0.85, "proj": "skull", "snd": "rocket", "vol": 0.0,
		"recoil": 0.08, "alt": "seekers", "alt_use": 3, "alt_rate": 1.4,
		"desc": "LMB screaming skull  |  RMB three hunting skulls"},
	"exsang": {"name": "THE EXSANGUINATOR", "slot": 7, "src": "white", "node": "beamCannon", "len": 0.84,
		"ammo": "cells", "beam": true, "dmg": 7.0, "rate": 0.05, "snd": "beam", "vol": -8.0,
		"recoil": 0.0, "alt": "nova", "alt_use": 40, "alt_rate": 1.6,
		"desc": "LMB drink their blood  |  RMB hemorrhage nova"},
}
const ORDER := ["chewer", "scatter", "grinder", "impaler", "mortar", "skullcaster", "exsang"]
const AMMO_MAX := {"bullets": 400, "shells": 60, "stakes": 60, "bombs": 40, "rockets": 40, "cells": 300}
const AMMO_NAME := {"bullets": "BULLETS", "shells": "SHELLS", "stakes": "STAKES", "bombs": "BILE", "rockets": "SKULLS", "cells": "BLOOD"}

var owned := {}
var ammo := {"bullets": 0, "shells": 0, "stakes": 0, "bombs": 0, "rockets": 0, "cells": 0}
var current := ""
var last := ""

var player: Player
var cam: Camera3D
var vm_cam: Camera3D
var holder: Node3D
var vm_layer: CanvasLayer
var _models := {}
var _muzzles := {}
var _rests := {}
var _cd := 0.0
var _tap := 0.0  # buffers a click shorter than a frame so quick taps always fire
var _switch_t := 0.0
var _pending := ""
var _spin := 0.0
var _spin_snd_cd := 0.0
var _beam_on := false
var _beam_mesh: MeshInstance3D
var _beam_player: AudioStreamPlayer
var _flash: MuzzleFlash
var _flash_light: OmniLight3D
var _flash_n := 0
var _vm_env: Environment
var _vm_flash_tw: Tween
var _brass: Mesh
var _shell_case: Mesh
## Per-weapon muzzle flash: tint, size, flame length, casing kind.
const FLASH := {
	"chewer": [Color(1.0, 0.78, 0.42), 1.1, 0.4, "brass"],
	"scatter": [Color(1.0, 0.62, 0.3), 1.55, 0.55, "shell"],
	"grinder": [Color(1.0, 0.82, 0.48), 1.05, 0.38, "brass"],
	"impaler": [Color(1.0, 0.4, 0.32), 0.95, 0.4, ""],
	"mortar": [Color(0.6, 1.0, 0.3), 1.1, 0.35, ""],
	"skullcaster": [Color(1.0, 0.5, 0.22), 1.45, 0.6, ""],
	"exsang": [Color(1.0, 0.16, 0.1), 1.3, 0.3, ""],
}
var _sway := Vector3.ZERO
var _recoil := 0.0
var _bob := 0.0
var _tracer_mat: StandardMaterial3D
var _beam_mat: StandardMaterial3D
var _drain_acc := 0.0


func _ready() -> void:
	cam = get_parent()
	player = Game.player
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	vm_layer = layer
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the gun layer is premultiplied: additive flashes and sparks add light without boxing in black
	var pm := CanvasItemMaterial.new()
	pm.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	svc.material = pm
	layer.add_child(svc)
	var sv := SubViewport.new()
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_2X
	svc.add_child(sv)
	vm_cam = Camera3D.new()
	vm_cam.cull_mask = 2
	vm_cam.fov = 64.0
	vm_cam.near = 0.01
	vm_cam.far = 10.0
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.56, 0.5, 0.46)
	e.ambient_light_energy = 2.1
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vm_cam.environment = e
	_vm_env = e
	sv.add_child(vm_cam)
	var key := DirectionalLight3D.new()
	key.light_cull_mask = 2
	key.light_color = Color(1.0, 0.72, 0.55)
	key.light_energy = 2.8
	key.rotation_degrees = Vector3(-35, 40, 0)
	add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_cull_mask = 2
	rim.light_color = Color(0.9, 0.2, 0.1)
	rim.light_energy = 1.4
	rim.rotation_degrees = Vector3(10, -150, 0)
	add_child(rim)
	var cool := DirectionalLight3D.new()
	cool.light_cull_mask = 2
	cool.light_color = Color(0.55, 0.65, 0.9)
	cool.light_energy = 0.9
	cool.rotation_degrees = Vector3(-10, 120, 0)
	add_child(cool)

	holder = Node3D.new()
	add_child(holder)

	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_tracer_mat.albedo_color = Color(1.0, 0.7, 0.35)
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.albedo_color = Color(1.0, 0.08, 0.05)

	# muzzle flash: an animated shader burst (see MuzzleFlash)
	_flash = MuzzleFlash.new()
	holder.add_child(_flash)
	_flash.set_layers(2)
	var brass_m := StandardMaterial3D.new()
	brass_m.albedo_color = Color(0.85, 0.62, 0.25)
	brass_m.metallic = 0.9
	brass_m.roughness = 0.3
	var bm := CylinderMesh.new()
	bm.top_radius = 0.006
	bm.bottom_radius = 0.006
	bm.height = 0.035
	bm.radial_segments = 6
	bm.material = brass_m
	_brass = bm
	var shell_m := StandardMaterial3D.new()
	shell_m.albedo_color = Color(0.55, 0.06, 0.04)
	shell_m.roughness = 0.5
	var sm := CylinderMesh.new()
	sm.top_radius = 0.011
	sm.bottom_radius = 0.011
	sm.height = 0.06
	sm.radial_segments = 6
	sm.material = shell_m
	_shell_case = sm
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.6, 0.3)
	_flash_light.omni_range = 9.0
	_flash_light.light_energy = 0.0
	_flash_light.shadow_enabled = false
	holder.add_child(_flash_light)

	_beam_mesh = MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.06
	bc.bottom_radius = 0.06
	bc.height = 1.0
	bc.radial_segments = 8
	bc.material = _beam_mat
	_beam_mesh.mesh = bc
	_beam_mesh.top_level = true
	_beam_mesh.visible = false
	_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam_mesh)
	_beam_player = AudioStreamPlayer.new()
	_beam_player.stream = Game.stream("beam")
	_beam_player.volume_db = -10.0
	add_child(_beam_player)


func give(id: String, with_ammo := true) -> bool:
	var d: Dictionary = DEFS[id]
	var new := not owned.has(id)
	owned[id] = true
	var got_ammo := false
	if with_ammo:
		var amounts := {"bullets": 80, "shells": 16, "stakes": 15, "bombs": 10, "rockets": 8, "cells": 100}
		got_ammo = add_ammo(d["ammo"], amounts[d["ammo"]])
	if new:
		_build_model(id)
		select(id)
		Game.hud.callout(d["name"], Color(0.95, 0.75, 0.3))
		Game.message(d["desc"].replace("LMB", "FIRE").replace("RMB", "ALT") if Game.touch else d["desc"], Color(0.75, 0.65, 0.5), 5.0)
	_update_hud()
	return new or got_ammo


func add_ammo(kind: String, n: int) -> bool:
	if ammo[kind] >= AMMO_MAX[kind]:
		return false
	ammo[kind] = mini(ammo[kind] + n, AMMO_MAX[kind])
	_update_hud()
	return true


func select(id: String) -> void:
	if not owned.has(id) or id == current or id == _pending:
		return
	_pending = id
	_switch_t = 0.22
	Game.snd2d("item_equip", -14.0, 1.2)


func _build_model(id: String) -> void:
	var d: Dictionary = DEFS[id]
	var src: Node3D = Game.scene("res://assets/guns/%s.glb" % d["src"]).instantiate()
	var gun: Node3D = src.get_node(d["node"])
	src.remove_child(gun)
	src.queue_free()
	gun.owner = null
	var root := Node3D.new()
	root.name = id
	holder.add_child(root)
	root.add_child(gun)
	gun.position = Vector3.ZERO
	# measure in the gun's own space (muzzle points +Z there)
	var aabb := AABB()
	var first := true
	for mi: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (gun.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		aabb = a if first else aabb.merge(a)
		first = false
		mi.layers = 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if d.has("shade"):
			# pale models blow out under the gun-layer lights: darken their albedo
			for k in mi.mesh.get_surface_count():
				var sm := mi.get_active_material(k) as BaseMaterial3D
				if sm:
					sm = sm.duplicate()
					sm.albedo_color = sm.albedo_color * Color(d["shade"], d["shade"], d["shade"], 1.0)
					mi.set_surface_override_material(k, sm)
	var s: float = d["len"] / maxf(aabb.size.z, 0.01)
	gun.scale = Vector3.ONE * s
	gun.rotation.y = PI
	var top := (aabb.position.y + aabb.size.y) * s
	var rear := -aabb.position.z * s
	var rest := Vector3(0.21, -0.11 - top, -0.04 - rear)
	root.position = rest
	_rests[id] = rest
	_models[id] = root
	var mz := gun.find_child("muzzle*", true, false) as Node3D
	if mz == null:
		# no muzzle empty in the model: put one at the front tip of the barrel
		mz = Node3D.new()
		mz.name = "muzzle_auto"
		gun.add_child(mz)
		mz.position = Vector3(aabb.get_center().x, aabb.position.y + aabb.size.y * 0.7, aabb.end.z + 0.02 / s)
	_muzzles[id] = mz
	root.visible = false


func muzzle_world() -> Vector3:
	if current != "" and _muzzles.has(current) and is_instance_valid(_muzzles[current]):
		return _muzzles[current].global_position
	return cam.global_position - cam.global_basis.z * 0.5 + cam.global_basis.y * -0.2


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("shoot") and not get_tree().paused and Game.player and Game.player.engaged():
		_tap = 0.18


func tick(delta: float, active: bool) -> void:
	vm_cam.global_transform = cam.global_transform
	_cd = maxf(_cd - delta, 0.0)
	if _switch_t > 0.0:
		_switch_t -= delta
		if _switch_t <= 0.0 and _pending != "":
			if current != "":
				_models[current].visible = false
				last = current
			current = _pending
			_pending = ""
			_models[current].visible = true
			_cd = maxf(_cd, 0.12)
			_update_hud()
	if active:
		_handle_switch_input()
	_animate(delta)
	if current == "" or _switch_t > 0.0:
		_set_beam(false)
		return
	var d: Dictionary = DEFS[current]
	_tap -= delta
	var shoot := active and (Input.is_action_pressed("shoot") or _tap > 0.0)
	var alt := active and Input.is_action_pressed("alt_fire")

	if current == "grinder":
		var want := shoot or alt
		_spin = move_toward(_spin, 1.0 if want else 0.0, delta / (0.45 if want else 0.8))
		_spin_snd_cd -= delta
		if want and _spin_snd_cd <= 0.0:
			_spin_snd_cd = 0.4
			Game.snd2d("spin", -14.0, 0.6 + _spin * 0.8)
		if shoot and _spin >= 1.0 and _cd <= 0.0:
			_fire_primary(d)
		return
	if d.get("beam", false):
		if shoot and ammo["cells"] > 0:
			_set_beam(true)
			_beam_tick(delta)
		else:
			_set_beam(false)
		if alt and _cd <= 0.0 and Input.is_action_just_pressed("alt_fire"):
			_fire_alt(d)
		return
	if shoot and _cd <= 0.0:
		_fire_primary(d)
	elif alt and _cd <= 0.0:
		_fire_alt(d)


func _handle_switch_input() -> void:
	for i in 7:
		if Input.is_action_just_pressed("w%d" % (i + 1)):
			select(ORDER[i])
	if Input.is_action_just_pressed("last_weapon") and last != "":
		select(last)
	var step := 0
	if Input.is_action_just_pressed("next_weapon"):
		step = 1
	elif Input.is_action_just_pressed("prev_weapon"):
		step = -1
	if step != 0 and current != "":
		var idx := ORDER.find(current if _pending == "" else _pending)
		for k in 7:
			idx = (idx + step + 7) % 7
			if owned.has(ORDER[idx]):
				select(ORDER[idx])
				break


func _animate(delta: float) -> void:
	if current == "":
		return
	var md := player.mouse_delta()
	_sway = _sway.lerp(Vector3(-md.x * 0.0004, md.y * 0.0004, 0.0), minf(10.0 * delta, 1.0))
	var sp := player.moving_speed()
	if player.is_on_floor():
		_bob += delta * sp * 0.85
	var bob := Vector3(cos(_bob) * 0.012, absf(sin(_bob)) * 0.016, 0.0) * clampf(sp / 9.5, 0.0, 1.0)
	_recoil = move_toward(_recoil, 0.0, delta * 1.4)
	var lower := 0.0
	if _switch_t > 0.0:
		lower = sin(clampf(_switch_t / 0.22, 0.0, 1.0) * PI) * 0.35
	var m: Node3D = _models[current]
	var rest: Vector3 = _rests[current]
	var jitter := Vector3.ZERO
	if current == "grinder" and _spin > 0.1:
		jitter = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.003 * _spin
	m.position = rest + _sway + bob + Vector3(0, -lower, _recoil * 1.6) + jitter
	m.rotation.x = _recoil * 2.0
	m.rotation.z = -_sway.x * 3.0


func _consume(kind: String, n: int) -> bool:
	if ammo[kind] < n:
		if _cd <= 0.0:
			Game.snd2d("dryfire", -6.0)
			_cd = 0.3
			_auto_switch()
		return false
	ammo[kind] -= n
	_update_hud()
	return true


func _auto_switch() -> void:
	for id in ["exsang", "skullcaster", "grinder", "chewer", "scatter", "impaler", "mortar"]:
		if owned.has(id) and ammo[DEFS[id]["ammo"]] > 0 and id != current:
			select(id)
			return


func _fire_primary(d: Dictionary) -> void:
	_tap = 0.0
	if not _consume(d["ammo"], 1):
		return
	_cd = d["rate"]
	Game.snd2d(d["snd"], d["vol"], 1.0, 0.07)
	if current == "scatter":
		get_tree().create_timer(0.38).timeout.connect(func(): Game.snd2d("shotgun_pump", -9.0, 1.0, 0.04))
	_kick(d)
	if d.has("proj"):
		_spawn_proj(d["proj"], 0)
	else:
		_hitscan(d["dmg"], d["pellets"], d["spread"], d["sever"], d.get("knock", 0.0))


func _fire_alt(d: Dictionary) -> void:
	var kind: String = d["alt"]
	if kind == "spin":
		return
	if not _consume(d["ammo"], d["alt_use"]):
		return
	_cd = d["alt_rate"]
	match kind:
		"saw":
			Game.snd2d("saw", -6.0)
			_kick(d)
			_spawn_proj("saw", 0)
		"slug":
			Game.snd2d("shotgun", 1.0, 0.7)
			_kick(d)
			_recoil += 0.06
			_slug()
		"charged":
			Game.snd2d("impaler", 0.0, 0.7)
			_kick(d)
			_spawn_proj("charged_stake", 0)
		"cluster":
			Game.snd2d("mortar", 0.0, 0.85)
			_kick(d)
			for i in 3:
				_spawn_proj("bile", i - 1)
		"seekers":
			Game.snd2d("rocket", 2.0, 0.8)
			_kick(d)
			for i in 3:
				_spawn_proj("seeker", i - 1)
		"nova":
			_nova()


func _kick(d: Dictionary) -> void:
	_recoil += d["recoil"] * 1.5 + 0.02
	player.kick_view(d["recoil"])
	Game.hud.shot_fired(d["recoil"])
	_muzzle_flash()


func _muzzle_flash() -> void:
	var mz: Node3D = _muzzles[current]
	var f: Array = FLASH.get(current, FLASH["chewer"])
	var tint: Color = f[0]
	var size: float = f[1] * randf_range(0.8, 1.25)
	var flen: float = f[2]
	var pos := mz.global_position
	_flash_n += 1
	var fast: bool = DEFS[current]["rate"] < 0.1
	_flash.fire(pos, cam.global_basis, tint, size, flen, 0.095 if fast else (0.11 if f[1] > 1.2 else 0.085))
	_flash_light.light_color = tint
	_flash_light.global_position = pos
	_flash_light.light_energy = 5.0 + size * 3.0
	var tw := create_tween()
	tw.tween_interval(0.035)
	tw.tween_property(_flash_light, "light_energy", 0.0, 0.07)
	# the shot lights the gun itself for a couple of frames
	if _vm_flash_tw:
		_vm_flash_tw.kill()
	_vm_env.ambient_light_color = Color(0.56, 0.5, 0.46).lerp(tint, 0.6)
	_vm_env.ambient_light_energy = 2.1 + 3.0 * size
	_vm_flash_tw = create_tween().set_parallel(true)
	_vm_flash_tw.tween_property(_vm_env, "ambient_light_energy", 2.1, 0.09).set_delay(0.03)
	_vm_flash_tw.tween_property(_vm_env, "ambient_light_color", Color(0.56, 0.5, 0.46), 0.09).set_delay(0.03)
	# fast weapons only puff every few shots
	var fwd := -cam.global_basis.z
	if not fast or _flash_n % 3 == 0:
		var smoke := Gore._particles(pos + fwd * 0.05, Gore.smoke_quad, 3 if fast else 5, 0.7, fwd + Vector3.UP * 0.3, 30.0, 0.4, 1.4 * f[1], -0.6, 0.12, 0.3 * f[1])
		smoke.layers = 2
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.55, 0.5, 0.46, 0.35))
		ramp.set_color(1, Color(0.4, 0.37, 0.35, 0.0))
		smoke.color_ramp = ramp
		var sp := Gore._particles(pos, Gore.spark_mesh, 4 if fast else 8, 0.16, fwd, 24.0, 6.0, 14.0, 4.0, 0.3, 0.7)
		sp.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
		sp.layers = 2
		var spr := Gradient.new()
		spr.set_color(0, tint)
		spr.set_color(1, tint * 0.4)
		sp.color_ramp = spr
	var kind: String = f[3]
	if kind != "" and (not fast or _flash_n % 2 == 0):
		var b := cam.global_basis
		var port := pos + b.z * 0.28 + b.x * 0.02 + b.y * 0.02
		var c := Gore._particles(port, _brass if kind == "brass" else _shell_case, 1, 0.55, (b.x * 1.0 + b.y * 0.9 + b.z * 0.2).normalized(), 14.0, 2.2, 3.4, 14.0, 0.9, 1.1)
		c.layers = 2
		c.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
		c.damping_min = 0.0
		c.damping_max = 0.0
		if not fast:
			get_tree().create_timer(0.45).timeout.connect(func(): Game.snd2d("casing", -20.0, randf_range(0.85, 1.2)))


# ------------------------------------------------------------------ hitscan
func _aim_dir(spread_deg: float) -> Vector3:
	var b := cam.global_basis
	if Game.touch:
		b = _assisted_basis(b)
	var a := randf() * TAU
	var r := sqrt(randf()) * deg_to_rad(spread_deg)
	return (-b.z + b.x * cos(a) * tan(r) + b.y * sin(a) * tan(r)).normalized()


## Touch screens: bend the aim a few degrees onto the nearest visible enemy near the crosshair.
func _assisted_basis(b: Basis) -> Basis:
	var fwd := -b.z
	var origin := cam.global_position
	var best: Vector3 = fwd
	var best_dot := cos(deg_to_rad(7.0))
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not e.has_method("aim_point"):
			continue
		var to: Vector3 = e.aim_point() - origin
		var dist := to.length()
		if dist > 45.0 or dist < 0.5:
			continue
		var d := fwd.dot(to / dist)
		if d > best_dot:
			var q := PhysicsRayQueryParameters3D.create(origin, e.aim_point(), Game.L_WORLD)
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				best_dot = d
				best = to / dist
	if best == fwd:
		return b
	return Basis.looking_at(best, b.y)


func _hitscan(dmg: float, pellets: int, spread: float, sever: float, knock: float) -> void:
	var origin := cam.global_position
	var mult := player.damage_mult()
	var any_hit := false
	var killed := false
	for i in pellets:
		var dir := _aim_dir(spread)
		var hit := Game.shot(origin, origin + dir * 220.0, [player.get_rid()])
		var end := origin + dir * 220.0
		if hit:
			end = hit.position
			var r := _apply_hit(hit, dmg * mult, dir, {"weapon": current, "sever": sever, "knock": knock / pellets * 3.0})
			any_hit = any_hit or r >= 0
			killed = killed or r == 1
		if i % 3 == 0 or pellets == 1:
			_tracer(muzzle_world(), end)
	if any_hit:
		Game.hud.hitmarker(killed)


## Returns -1 for world hits, 0 for a flesh hit, 1 for a kill.
func _apply_hit(hit: Dictionary, dmg: float, dir: Vector3, src: Dictionary) -> int:
	var c: Object = hit.collider
	if c is Area3D and c.has_meta("owner"):
		var o: Object = c.get_meta("owner")
		if is_instance_valid(o) and o.has_method("take_hit"):
			Game.snd("flesh", hit.position, -6.0, 1.0, 0.15, 0.05)
			return 1 if o.take_hit(c.get_meta("part"), dmg, hit.position, dir, src) else 0
	Game.snd("stonehit", hit.position, -12.0, 1.0, 0.2, 0.06)
	Gore.sparks(hit.position, hit.normal, 5)
	Gore.impact(hit.position, hit.normal)
	Gore.dust(hit.position, hit.normal)
	Gore.bullet_hole(hit.position, hit.normal)
	return -1


func _tracer(a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	if len < 0.5:
		return
	var t := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.018, 0.018, minf(len, 14.0))
	bm.material = _tracer_mat
	t.mesh = bm
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Gore.root().add_child(t)
	var dir := (b - a) / len
	var mid := a + dir * minf(len, 14.0) * 0.5 + dir * randf_range(0.0, maxf(len - 14.0, 0.0))
	t.look_at_from_position(mid, mid + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	get_tree().create_timer(0.045).timeout.connect(t.queue_free)


func _slug() -> void:
	var origin := cam.global_position
	var dir := _aim_dir(0.2)
	var exclude: Array[RID] = [player.get_rid()]
	var from := origin
	var end := origin + dir * 250.0
	var mult := player.damage_mult()
	var killed := false
	for i in 6:
		var hit := Game.shot(from, origin + dir * 250.0, exclude)
		if hit.is_empty():
			break
		var r := _apply_hit(hit, 120.0 * mult, dir, {"weapon": "slug", "sever": 3.5, "knock": 12.0})
		killed = killed or r == 1
		end = hit.position
		if r < 0:
			break
		exclude.append(hit.rid)
		from = hit.position
	for k in 3:
		_tracer(muzzle_world(), end)
	Game.hud.hitmarker(killed)


# ------------------------------------------------------------------ projectiles
func _spawn_proj(kind: String, side: int) -> void:
	var dir := _aim_dir(0.4)
	if side != 0:
		dir = dir.rotated(cam.global_basis.y, deg_to_rad(7.0 * side))
	var p := Projectile.new()
	p.kind = kind
	p.from_player = true
	p.dmg_mult = player.damage_mult()
	Gore.root().add_child(p)
	var start := cam.global_position + dir * 0.6 + cam.global_basis.y * -0.15
	p.launch(start, dir)


# ------------------------------------------------------------------ exsanguinator
func _set_beam(on: bool) -> void:
	if on == _beam_on:
		return
	_beam_on = on
	_beam_mesh.visible = on
	if on:
		_beam_player.play()
	else:
		_beam_player.stop()


func _beam_tick(delta: float) -> void:
	var origin := cam.global_position
	var dir := -cam.global_basis.z
	var hit := Game.shot(origin, origin + dir * 45.0, [player.get_rid()])
	var end: Vector3 = hit.position if hit else origin + dir * 45.0
	var a := muzzle_world()
	var len := a.distance_to(end)
	var bdir := (end - a).normalized()
	var x := bdir.cross(Vector3.UP if absf(bdir.y) < 0.95 else Vector3.RIGHT).normalized()
	var w := randf_range(0.7, 1.5)
	_beam_mesh.global_transform = Transform3D(Basis(x * w, bdir * len, x.cross(bdir) * w), (a + end) * 0.5)
	_flash_light.global_position = a
	_flash_light.light_color = Color(1.0, 0.1, 0.05)
	if randf() < 0.3:
		Gore.embers(end, 2, 0.15, Color(1.0, 0.1, 0.05))
	_flash_light.light_energy = randf_range(1.5, 3.0)
	_recoil = 0.01 + randf() * 0.01
	if _cd > 0.0:
		return
	_cd = DEFS["exsang"]["rate"]
	_drain_acc += 0.6
	if _drain_acc >= 1.0:
		_drain_acc -= 1.0
		ammo["cells"] = maxi(ammo["cells"] - 1, 0)
		_update_hud()
	if hit:
		var r := _apply_hit(hit, DEFS["exsang"]["dmg"] * player.damage_mult(), dir, {"weapon": "exsang", "sever": 0.4, "beam": true})
		if r >= 0:
			player.heal(DEFS["exsang"]["dmg"] * 0.3, 200.0)
			_drain_fx(hit.position, a)
			if r == 1:
				Game.hud.hitmarker(true)


func _drain_fx(from: Vector3, to: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.mesh = Gore.droplet
	p.amount = 6
	p.lifetime = 0.35
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = false
	p.gravity = Vector3.ZERO
	var dir := (to - from)
	p.direction = dir.normalized()
	p.spread = 6.0
	p.initial_velocity_min = dir.length() / 0.35 * 0.8
	p.initial_velocity_max = dir.length() / 0.35
	Gore.root().add_child(p)
	p.global_position = from
	p.emitting = true
	p.finished.connect(p.queue_free)


func _nova() -> void:
	Game.snd2d("nova", 2.0)
	player.add_trauma(0.5)
	var center := player.global_position + Vector3.UP
	var shell := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.9, 0.05, 0.02, 0.6)
	sm.material = m
	shell.mesh = sm
	Gore.root().add_child(shell)
	shell.global_position = center
	var tw := shell.create_tween()
	tw.tween_property(shell, "scale", Vector3.ONE * 11.0, 0.35)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.4)
	tw.tween_callback(shell.queue_free)
	var hits := 0
	for n in get_tree().get_nodes_in_group("damageable"):
		if not (n is Node3D) or not n.has_method("take_hit"):
			continue
		var d: float = n.global_position.distance_to(center)
		if d < 11.0:
			var dir: Vector3 = (n.global_position - center).normalized()
			n.take_hit("", 170.0 * (1.0 - d / 14.0) * player.damage_mult(), n.global_position + Vector3.UP, dir, {"weapon": "nova", "knock": 18.0, "sever": 2.5, "explosive": true})
			hits += 1
	player.heal(10.0 * hits, 200.0)


func _update_hud() -> void:
	if Game.hud == null:
		return
	var id := current if _pending == "" else _pending
	if id == "":
		return
	var d: Dictionary = DEFS[id]
	Game.hud.update_weapon(d["name"], AMMO_NAME[d["ammo"]], ammo[d["ammo"]], owned, id)
