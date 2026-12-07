class_name Enemy
extends CharacterBody3D
## Every creature from Bellmourn's crypts. Bone-accurate hitboxes, real dismemberment
## (legless zombies crawl, headless ones run), and per-type nastiness.

const MON := "res://assets/bm/monsters/"

const DEFS := {
	"walker": {"models": ["zombie_1", "zombie_2", "zombie_3", "zombie_4", "zombie_5", "zombie_6"], "rig": "ue", "anims": "zombie",
		"scale": [0.95, 1.12], "hp": 48.0, "dmg": 12.0, "reach": 1.8, "run_chance": 0.4, "climb": true, "mass": 1.0, "drop": 0.4, "voice": "groan", "aggro": 26.0},
	# horde fodder: slow, soft, comes in crowds, falls apart when you look at it hard
	"shambler": {"models": ["zombie_1", "zombie_2", "zombie_3", "zombie_4", "zombie_5", "zombie_6"], "rig": "ue", "anims": "zombie",
		"scale": [0.9, 1.1], "hp": 30.0, "dmg": 8.0, "reach": 1.7, "run_chance": 0.18, "climb": true, "mass": 0.8, "drop": 0.08,
		"voice": "groan", "aggro": 80.0, "corpse": 16.0, "fragile": true},
	"ogre": {"models": ["zombie_ogre"], "rig": "ue", "anims": "zombie", "scale": [1.6, 1.7], "hp": 520.0, "dmg": 28.0, "reach": 2.8,
		"charge": true, "throw": true, "mass": 4.0, "drop": 1.0, "loot": 3, "voice": "roar", "aggro": 40.0, "weapon_drop": "grinder"},
	"necro": {"models": ["zombie_necromancer"], "rig": "ue", "anims": "caster", "scale": [1.05, 1.12], "hp": 150.0, "dmg": 14.0, "reach": 1.8,
		"caster": true, "mass": 1.0, "drop": 1.0, "loot": 2, "voice": "groan", "aggro": 40.0},
	"bloater": {"models": ["plague_giant_1", "plague_giant_2"], "rig": "mixamo", "anims": "tripo", "scale": [3.3, 3.5], "hp": 520.0, "dmg": 30.0, "reach": 3.6,
		"speed": 1.9, "bloat": true, "mass": 6.0, "drop": 1.0, "loot": 3, "voice": "roar", "aggro": 36.0},
	"bloater_armored": {"models": ["plague_giant_armored"], "rig": "mixamo", "anims": "tripo", "scale": [3.6, 3.7], "hp": 900.0, "dmg": 36.0, "reach": 3.8,
		"speed": 1.7, "bloat": true, "mass": 8.0, "drop": 1.0, "loot": 4, "voice": "roar", "aggro": 40.0, "armor": 0.65},
	"demon": {"models": ["night_demon_red"], "rig": "mixamo", "anims": "tripo", "scale": [2.8, 3.0], "hp": 330.0, "dmg": 24.0, "reach": 2.8,
		"speed": 8.0, "teleport": true, "leap": true, "mass": 3.0, "drop": 1.0, "loot": 2, "voice": "shriek", "aggro": 45.0},
	"harpy": {"models": ["harpy_undead_1"], "rig": "mixamo", "anims": "tripo", "scale": [2.0, 2.15], "hp": 95.0, "dmg": 14.0, "reach": 2.0,
		"speed": 10.0, "flyer": true, "grab": true, "mass": 1.0, "drop": 0.5, "voice": "scream", "aggro": 50.0},
	"spider": {"models": ["spider_red"], "rig": "spider", "anims": "spider", "scale": [2.4, 2.8], "hp": 85.0, "dmg": 12.0, "reach": 2.2,
		"speed": 8.5, "leap": true, "climb": true, "mass": 1.0, "drop": 0.35, "voice": "shriek", "aggro": 30.0},
}

const ANIMS := {
	"zombie": {"idle": ["Zombie_Idle"], "walk": ["walk_shamble", "walk_drag", "walk_reach", "walk_stagger", "Zombie_Walk_Fwd"],
		"run": ["run_charge", "run_frenzy", "run_lope", "run_hobble"], "attack": ["attack_rake", "attack_flurry", "attack_bite", "attack_pounce"],
		"hit": ["Hit_Chest", "Hit_Head"], "knock": ["Hit_Knockback"], "death": ["Death01"], "getup": ["LayToIdle"],
		"crawl": ["crawl"], "crawl_attack": ["crawl_attack"], "climb": ["walk_reach"], "throw": ["attack_rake"], "leap": ["attack_pounce"], "roar": ["Zombie_Scratch"]},
	"caster": {"idle": ["idle"], "walk": ["walk", "stride"], "run": ["run"], "attack": ["bolt"], "hit": ["hit", "hit_head"], "knock": ["knock"],
		"death": ["death"], "getup": [], "crawl": ["crawl"], "crawl_attack": ["crawl_attack"], "climb": ["walk"], "roar": ["cast_in"]},
	"tripo": {"idle": ["idle", "idle2"], "walk": ["walk", "walk2"], "run": ["run", "run2"], "attack": ["atk1", "atk2", "atk3"],
		"hit": ["hit", "hit2"], "knock": ["hit2"], "death": ["death", "death2"], "getup": [], "crawl": [], "crawl_attack": [],
		"climb": ["climb", "run"], "fly": ["fly", "fly2"], "leap": ["jump"], "roar": ["roar"]},
	"spider": {"idle": ["idle"], "walk": ["walk"], "run": ["run", "run2"], "attack": ["atk1", "atk2", "atk3"], "hit": ["hit"], "knock": ["hit"],
		"death": ["death", "death2"], "getup": [], "crawl": [], "crawl_attack": [], "climb": ["run"], "leap": ["jump"], "roar": ["roar"]},
}

## part: [bone, end bone, shape, radius as fraction of height, sever?, kind]
const RIGS := {
	"ue": [
		["head", "Head", "", "head", 0.075, true, "head"],
		["chest", "spine_02", "neck_01", "cap", 0.11, false, "torso"],
		["belly", "pelvis", "spine_02", "cap", 0.105, false, "torso"],
		["arm_l", "upperarm_l", "lowerarm_l", "cap", 0.042, true, "arm"],
		["fore_l", "lowerarm_l", "hand_l", "cap", 0.036, true, "arm"],
		["arm_r", "upperarm_r", "lowerarm_r", "cap", 0.042, true, "arm"],
		["fore_r", "lowerarm_r", "hand_r", "cap", 0.036, true, "arm"],
		["thigh_l", "thigh_l", "calf_l", "cap", 0.058, true, "leg"],
		["calf_l", "calf_l", "foot_l", "cap", 0.046, true, "leg"],
		["thigh_r", "thigh_r", "calf_r", "cap", 0.058, true, "leg"],
		["calf_r", "calf_r", "foot_r", "cap", 0.046, true, "leg"],
	],
	"mixamo": [
		["head", "mixamorig_Head", "", "head", 0.075, true, "head"],
		["chest", "mixamorig_Spine1", "mixamorig_Neck", "cap", 0.12, false, "torso"],
		["belly", "mixamorig_Hips", "mixamorig_Spine1", "cap", 0.12, false, "torso"],
		["arm_l", "mixamorig_LeftArm", "mixamorig_LeftForeArm", "cap", 0.045, true, "arm"],
		["fore_l", "mixamorig_LeftForeArm", "mixamorig_LeftHand", "cap", 0.04, true, "arm"],
		["arm_r", "mixamorig_RightArm", "mixamorig_RightForeArm", "cap", 0.045, true, "arm"],
		["fore_r", "mixamorig_RightForeArm", "mixamorig_RightHand", "cap", 0.04, true, "arm"],
		["thigh_l", "mixamorig_LeftUpLeg", "mixamorig_LeftLeg", "cap", 0.06, true, "leg"],
		["calf_l", "mixamorig_LeftLeg", "mixamorig_LeftFoot", "cap", 0.05, true, "leg"],
		["thigh_r", "mixamorig_RightUpLeg", "mixamorig_RightLeg", "cap", 0.06, true, "leg"],
		["calf_r", "mixamorig_RightLeg", "mixamorig_RightFoot", "cap", 0.05, true, "leg"],
		["wing_l", "WingL1", "WingL2", "cap", 0.07, true, "wing"],
		["wing_r", "WingR1", "WingR2", "cap", 0.07, true, "wing"],
	],
	"spider": [
		["head", "Head", "", "head", 0.13, true, "head"],
		["body", "Body", "Head", "cap", 0.16, false, "torso"],
		["abdomen", "Abdomen", "AbdomenTip", "cap", 0.19, false, "torso"],
		["leg_l1", "LegL1a", "LegL1c", "cap", 0.035, true, "leg"], ["leg_l2", "LegL2a", "LegL2c", "cap", 0.035, true, "leg"],
		["leg_l3", "LegL3a", "LegL3c", "cap", 0.035, true, "leg"], ["leg_l4", "LegL4a", "LegL4c", "cap", 0.035, true, "leg"],
		["leg_l5", "LegL5a", "LegL5c", "cap", 0.035, true, "leg"],
		["leg_r1", "LegR1a", "LegR1c", "cap", 0.035, true, "leg"], ["leg_r2", "LegR2a", "LegR2c", "cap", 0.035, true, "leg"],
		["leg_r3", "LegR3a", "LegR3c", "cap", 0.035, true, "leg"], ["leg_r4", "LegR4a", "LegR4c", "cap", 0.035, true, "leg"],
		["leg_r5", "LegR5a", "LegR5c", "cap", 0.035, true, "leg"],
	],
}
const SEVER_FRAC := {"head": 0.42, "arm": 0.3, "leg": 0.36, "wing": 0.3}

var def_id := "walker"
var def: Dictionary
var spawn_mode := "normal"   # normal | lying | rise | drop
var hp := 60.0
var max_hp := 60.0
var dead := false
var gibbed := false
var awake := false
var state := "idle"
var crawler := false
var arms_lost := 0
var legs_lost := 0
var flyer := false
var height := 1.8
var _shadow: MeshInstance3D
static var _shadow_mat: StandardMaterial3D
var corpse_hp := 70.0
var scale_k := 1.0

var model: Node3D
var skel: Skeleton3D
var ap: AnimationPlayer
var mod: SeverModifier
var scene_res: PackedScene
var parts := {}
var _anim_set: Dictionary
var _walk := ""
var _run := ""
var _runner := false
var _t := 0.0
var _cd := {}
var _atk_hits: Array = []
var _atk_len := 0.0
var _atk_dmg := 0.0
var _sight_t := 0.0
var _los := false
var _voice_t := 3.0
var _pinned: Node3D = null
var _charge_dir := Vector3.ZERO
var _special_t := 0.0
var _orbit := 0.0
var _carry_hp := 0.0
var _headless_t := 0.0
var _corpse_t := 0.0
var _far := false
var _far_t := 0.0
var _beam_burn := 0.0
var _cast_target: Enemy = null
var _cast_kind := 0
var _counted := false
var _cast_line: MeshInstance3D


static func spawn(id: String, pos: Vector3, yaw := 0.0, mode := "normal") -> Enemy:
	var e := Enemy.new()
	e.def_id = id
	e.spawn_mode = mode
	Gore.root().add_child(e)
	e.global_position = pos
	e.rotation.y = yaw
	return e


func _ready() -> void:
	def = DEFS[def_id]
	add_to_group("damageable")
	add_to_group("enemies")
	Game.total_enemies += 1
	collision_layer = Game.L_ENEMY
	collision_mask = Game.L_WORLD | Game.L_PLAYER | Game.L_ENEMY
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(55)
	max_hp = def["hp"]
	hp = max_hp
	flyer = def.get("flyer", false)
	var sc: Array = def["scale"]
	scale_k = randf_range(sc[0], sc[1])
	var name_pick: String = def["models"].pick_random()
	scene_res = Game.scene(MON + name_pick + ".glb")
	model = scene_res.instantiate()
	add_child(model)
	model.rotation.y = PI
	model.scale = Vector3.ONE * scale_k
	ap = model.find_children("*", "AnimationPlayer", true, false)[0]
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	_anim_set = ANIMS[def["anims"]]
	_setup_loops()
	mod = SeverModifier.new()
	skel.add_child(mod)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 2.0
		_add_rim(mi)
	_measure()
	_build_body()
	_build_hitboxes()
	if not flyer:
		_add_contact_shadow()
	_runner = randf() < def.get("run_chance", 1.0)
	_walk = _pick("walk")
	_run = _pick("run")
	corpse_hp = def.get("corpse", max_hp * 0.8 + 40.0)
	_voice_t = randf_range(2.0, 7.0) if not def.get("fragile", false) else randf_range(5.0, 18.0)
	match spawn_mode:
		"lying":
			state = "lying"
			_play(_pick("getup"), 0.0)
			ap.seek(0.0, true)
			ap.pause()
		"rise":
			_rise()
		"drop":
			awake = true
			state = "chase"
		"corpse":
			dead = true
			state = "dead"
			collision_layer = 0
			collision_mask = Game.L_WORLD
			remove_from_group("enemies")
			add_to_group("corpses")
			Game.total_enemies -= 1
			var dn := _pick("death")
			_play(dn, 0.0)
			ap.seek(ap.get_animation(dn).length - 0.05, true)
			_corpse_t = 10.0
		_:
			_play(_pick("idle"))
	if flyer:
		_play(_pick("fly"))


func _setup_loops() -> void:
	for n in ap.get_animation_list():
		var l := n.to_lower()
		var loop := (l.contains("idle") or l.contains("walk") or l.contains("run") or l.contains("fly") or l == "crawl"
			or l.contains("cast_hold") or l == "tend" or l == "guard" or l == "climb") and not l.contains("layto")
		var a := ap.get_animation(n)
		if a:
			a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE


func _pick(key: String) -> String:
	var list: Array = _anim_set.get(key, [])
	if list.is_empty():
		return ""
	return list.pick_random()


func _play(n: String, blend := 0.2, speed := 1.0) -> void:
	if n == "" or not ap.has_animation(n):
		return
	ap.speed_scale = speed
	if ap.current_animation == n and ap.is_playing():
		return
	ap.play(n, blend)


func _replay(n: String, blend := 0.12, speed := 1.0) -> float:
	if n == "" or not ap.has_animation(n):
		return 0.6
	ap.speed_scale = speed
	ap.play(n, blend)
	ap.seek(0.0, true)
	return ap.get_animation(n).length / speed


func _bone(name: String) -> int:
	return skel.find_bone(name)


func _rest(i: int) -> Transform3D:
	return skel.get_bone_global_rest(i)


func _measure() -> void:
	var to_model := model.global_transform.affine_inverse() * skel.global_transform
	var top := 0.0
	for i in skel.get_bone_count():
		top = maxf(top, (to_model * _rest(i).origin).y)
	if def["rig"] == "spider":
		height = 0.5 * scale_k
	else:
		height = top * 1.1 * scale_k


func _build_body() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	if def["rig"] == "spider":
		cap.radius = 0.32 * scale_k
		cap.height = maxf(cap.radius * 2.0, 0.6 * scale_k)
	else:
		cap.radius = clampf(height * 0.17, 0.32, 1.3)
		cap.height = maxf(height, cap.radius * 2.0)
	cs.shape = cap
	cs.position.y = cap.height * 0.5
	cs.name = "Body"
	add_child(cs)


func _build_hitboxes() -> void:
	var sk_scale := skel.global_transform.basis.get_scale().x
	var unit := height / sk_scale   # skeleton units per "one character height"
	if def["rig"] == "spider":
		unit = 1.0 * scale_k / sk_scale
	for spec in RIGS[def["rig"]]:
		var b := _bone(spec[1])
		if b < 0:
			continue
		var r: float = spec[4] * unit
		var shape: Shape3D
		var xf := Transform3D.IDENTITY
		var p0 := _rest(b).origin
		if spec[3] == "head":
			var par := skel.get_bone_parent(b)
			var up := (p0 - _rest(par).origin).normalized() if par >= 0 else Vector3.UP
			var s := SphereShape3D.new()
			s.radius = r
			shape = s
			xf.origin = p0 + up * r * 0.7
		else:
			var e := _bone(spec[2])
			var p1 := _rest(e).origin if e >= 0 else p0 + Vector3.UP * r * 4.0
			if spec[6] == "arm" and spec[0].begins_with("fore"):
				p1 += (p1 - p0) * 0.35
			var axis := p1 - p0
			var c := CapsuleShape3D.new()
			c.radius = r
			c.height = axis.length() + r * 2.0
			shape = c
			var y := axis.normalized()
			var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
			xf = Transform3D(Basis(x, y, x.cross(y)), (p0 + p1) * 0.5)
		var att := BoneAttachment3D.new()
		skel.add_child(att)
		att.bone_idx = b
		var area := Area3D.new()
		area.collision_layer = Game.L_HITBOX
		area.collision_mask = 0
		area.monitoring = false
		area.set_meta("owner", self)
		area.set_meta("part", spec[0])
		att.add_child(area)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.transform = _rest(b).affine_inverse() * xf
		area.add_child(cs)
		parts[spec[0]] = {"bone": b, "sever": spec[5], "kind": spec[6], "dmg": 0.0, "cut": false, "area": area}


# ------------------------------------------------------------------ helpers
func is_dead() -> bool:
	return dead


func aim_point() -> Vector3:
	return global_position + Vector3.UP * height * (0.25 if crawler else 0.6)


func _player() -> Player:
	return Game.player


func _ready_cd(k: String) -> bool:
	return _cd.get(k, 0.0) <= 0.0


func _set_cd(k: String, t: float) -> void:
	_cd[k] = t


func _face_to(target: Vector3, delta: float, rate := 6.0) -> void:
	var to := target - global_position
	to.y = 0.0
	if to.length() < 0.05:
		return
	var want := atan2(-to.x, -to.z)
	rotation.y = lerp_angle(rotation.y, want, minf(rate * delta, 1.0))


func _forward() -> Vector3:
	return -global_basis.z


func wake() -> void:
	if awake or dead:
		return
	awake = true
	if state == "lying":
		_rise()
	elif state == "idle":
		state = "chase"
	if randf() < 0.6:
		_say()


func _say(vol := -4.0) -> void:
	var pitch := clampf(1.6 / scale_k, 0.45, 1.6) if def["rig"] != "spider" else 1.6
	if def["voice"] == "roar":
		pitch = 1.0 / sqrt(scale_k * 0.6)
	Game.snd(def["voice"], global_position + Vector3.UP * height * 0.8, vol, pitch, 0.15)


const RIM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec4 rim_color : source_color = vec4(0.62, 0.56, 0.48, 1.0);
uniform float power = 2.6;
uniform float strength = 0.55;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), power);
	ALBEDO = rim_color.rgb * f * strength;
}
"""
static var _rim_mat: ShaderMaterial


## A soft dark blot at the feet: grounds the body now that the key light casts no shadows.
func _add_contact_shadow() -> void:
	if _shadow_mat == null:
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0.5))
		g.set_color(1, Color(0, 0, 0, 0))
		g.add_point(0.5, Color(0, 0, 0, 0.3))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.98, 0.5)
		gt.width = 64
		gt.height = 64
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.albedo_texture = gt
		_shadow_mat.disable_fog = true
		_shadow_mat.render_priority = -1
	_shadow = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	var w := clampf(height * 0.75, 0.9, 4.5)
	pm.size = Vector2(w, w)
	_shadow.mesh = pm
	_shadow.material_override = _shadow_mat
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.position = Vector3(0, 0.04, 0)
	add_child(_shadow)


static func _add_rim(mi: MeshInstance3D) -> void:
	if _rim_mat == null:
		var sh := Shader.new()
		sh.code = RIM_SHADER
		_rim_mat = ShaderMaterial.new()
		_rim_mat.shader = sh
	if mi.mesh == null:
		return
	for i in mi.mesh.get_surface_count():
		var m := mi.get_active_material(i)
		if m is BaseMaterial3D and m.next_pass == null:
			m.next_pass = _rim_mat


func _rise() -> void:
	state = "getup"
	awake = true
	var g := _pick("getup")
	if g == "":
		state = "chase"
		return
	_t = 0.0
	_special_t = _replay(g, 0.0, 1.25)
	Gore.dust(global_position + Vector3.UP * 0.2, Vector3.UP)
	Game.snd("rubble", global_position, -10.0, 1.3)


# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	for k in _cd.keys():
		_cd[k] -= delta
	_t += delta
	if is_instance_valid(_pinned):
		velocity = Vector3.ZERO
		return
	_pinned = null
	var p := _player()
	if dead:
		_corpse_physics(delta)
		return
	_far_t -= delta
	if _far_t <= 0.0:
		_far_t = 0.5
		var far := p != null and global_position.distance_to(p.global_position) > 85.0 and not awake
		if far != _far:
			_far = far
			ap.active = not far
	if _far:
		return
	if p == null:
		return
	var to_p := p.global_position - global_position
	var dist := Vector2(to_p.x, to_p.z).length()
	_sight_t -= delta
	if _sight_t <= 0.0:
		_sight_t = 0.35
		_los = Game.world_ray(global_position + Vector3.UP * height * 0.8, p.global_position + Vector3.UP * 1.4).is_empty()
		if not awake and state != "lying" and dist < def["aggro"] and _los:
			wake()
		if not awake and state == "lying" and dist < 7.0:
			wake()
	if awake and not p.dead:
		_voice_t -= delta
		if _voice_t <= 0.0:
			_voice_t = randf_range(4.0, 9.0)
			if dist < 30.0:
				_say(-6.0)

	if flyer:
		_fly_logic(delta, p, to_p, dist)
		move_and_slide()
		return

	var move := Vector3.ZERO
	var spd := 0.0
	match state:
		"lying", "idle":
			pass
		"getup":
			if _t >= _special_t:
				state = "chase"
		"hurt":
			if _t >= _special_t:
				state = "chase"
		"attack":
			_face_to(p.global_position, delta, 4.0)
			_attack_tick(p, dist)
		"charge":
			spd = 12.0
			_charge_dir = _charge_dir.slerp(Vector3(to_p.x, 0, to_p.z).normalized(), minf(0.8 * delta, 1.0))
			move = _charge_dir
			_face_to(global_position + _charge_dir, delta, 10.0)
			if dist < 2.6 and to_p.y < 2.5:
				p.take_damage(def["dmg"] * 1.2, global_position)
				p.launch(_charge_dir * 16.0 + Vector3.UP * 6.0)
				Game.hud.splatter(0.6)
				Game.snd("crunch", p.global_position, 2.0)
				state = "chase"
				_set_cd("charge", 7.0)
			elif _t > 0.25 and is_on_wall():
				state = "hurt"
				_t = 0.0
				_special_t = 1.8
				_replay(_pick("knock"))
				Game.snd("rubble", global_position, 2.0, 0.7)
				p.add_trauma(clampf(1.0 - dist / 25.0, 0.0, 0.5))
				_set_cd("charge", 7.0)
			elif _t > 2.4:
				state = "chase"
				_set_cd("charge", 5.0)
		"leap":
			if is_on_floor() and _t > 0.2:
				state = "chase"
			elif dist < def["reach"] + 0.6 and absf(to_p.y) < 2.5 and _ready_cd("leaphit"):
				_set_cd("leaphit", 1.0)
				p.take_damage(def["dmg"] * 1.3, global_position)
				Game.hud.splatter(0.5)
		"cast":
			_cast_tick(delta, p)
		"vomit":
			_face_to(p.global_position, delta, 3.0)
			_vomit_tick(delta, p)
		"teleport":
			if _t >= 0.45:
				_teleport_arrive(p)
		"chase":
			_face_to(p.global_position, delta, 8.0 if def_id in ["demon", "spider"] else 5.0)
			_chase_decisions(p, to_p, dist)
			if state == "chase":
				spd = _move_speed()
				move = Vector3(to_p.x, 0, to_p.z).normalized()
				if def.get("caster", false):
					if dist < 9.0:
						move = -move
					elif dist < 16.0 and _los:
						move = move.rotated(Vector3.UP, PI / 2) * (1.0 if int(_t / 3.0) % 2 == 0 else -1.0)
						spd *= 0.6
				_play_move_anim(spd)

	var climbing := false
	if state == "chase" and def.get("climb", false) and is_on_wall() and to_p.y > 1.0 and dist < 18.0:
		climbing = true
		velocity.y = 3.4 * maxf(scale_k * 0.8, 1.0)
		_play(_pick("climb"), 0.2, 1.4)
	if state not in ["chase", "charge"]:
		spd = 0.0 if state != "leap" else -1.0
	if spd >= 0.0:
		var target_v := move * spd
		var accel := 10.0 if is_on_floor() else 1.5
		velocity.x = move_toward(velocity.x, target_v.x, accel * maxf(spd, 4.0) * delta)
		velocity.z = move_toward(velocity.z, target_v.z, accel * maxf(spd, 4.0) * delta)
	if not climbing:
		velocity.y -= 22.0 * delta
	move_and_slide()


func _move_speed() -> float:
	var base: float = def.get("speed", 0.0)
	if crawler:
		return 0.95 * scale_k
	if base <= 0.0:
		base = (3.6 if _runner else 1.25) * scale_k
		if def_id == "ogre":
			base = 4.6
		if def.get("caster", false):
			base = 2.8
	base *= pow(0.82, legs_lost) if not crawler else 1.0
	return base


func _play_move_anim(spd: float) -> void:
	if crawler:
		_play(_pick("crawl"), 0.25, 1.3)
	elif def["anims"] == "zombie":
		_play(_run if (_runner or def_id == "ogre") else _walk, 0.25, 1.15 if _runner else 2.1)
	elif def["anims"] == "tripo" or def["anims"] == "spider":
		_play(_run if spd > 4.0 else _walk, 0.25, clampf(spd / (6.0 if spd > 4.0 else 2.0), 0.6, 1.8))
	else:
		_play(_run if spd > 3.0 else _walk, 0.25)


func _chase_decisions(p: Player, to_p: Vector3, dist: float) -> void:
	if p.dead:
		return
	var reach: float = def["reach"] * (0.6 if crawler else 1.0)
	if def.get("caster", false):
		if _ready_cd("cast") and _try_raise():
			return
		if _ready_cd("bolt") and _los and dist < 35.0:
			_start_bolt(p, dist)
			return
	if def.get("bloat", false) and _ready_cd("vomit") and dist > 4.0 and dist < 15.0 and _los:
		_start_vomit()
		return
	if def.get("charge", false) and _ready_cd("charge") and dist > 7.0 and dist < 24.0 and _los and absf(to_p.y) < 2.5:
		state = "charge"
		_t = 0.0
		_charge_dir = Vector3(to_p.x, 0, to_p.z).normalized()
		_play("run_charge", 0.15, 1.5)
		_say(2.0)
		return
	if def.get("throw", false) and _ready_cd("throw") and dist > 10.0 and dist < 32.0 and _los:
		_start_throw(p)
		return
	if def.get("teleport", false) and _ready_cd("teleport") and (dist > 8.0 or not _los):
		_start_teleport()
		return
	if def.get("leap", false) and _ready_cd("leap") and dist > 4.0 and dist < 11.0 and _los and is_on_floor() and not crawler:
		state = "leap"
		_t = 0.0
		_set_cd("leap", randf_range(3.0, 5.0))
		var dir := Vector3(to_p.x, 0, to_p.z).normalized()
		velocity = dir * (12.0 + dist * 0.4) + Vector3.UP * (5.5 + maxf(to_p.y, 0.0) * 1.2)
		_replay(_pick("leap"), 0.1, 1.3)
		_say(0.0)
		return
	if def["anims"] == "zombie" and _runner and not crawler and _ready_cd("pounce") and dist > 3.5 and dist < 6.5 and _los and is_on_floor():
		state = "leap"
		_t = 0.0
		_set_cd("pounce", randf_range(5.0, 9.0))
		velocity = Vector3(to_p.x, 0, to_p.z).normalized() * 8.0 + Vector3.UP * 4.5
		_replay("attack_pounce", 0.1, 1.2)
		return
	if dist < reach and absf(to_p.y) < height * 0.9 + 1.0 and _ready_cd("attack"):
		_start_attack()


func _start_attack() -> void:
	state = "attack"
	_t = 0.0
	var n := _pick("crawl_attack") if crawler else _pick("attack")
	if arms_lost >= 2 and def["anims"] == "zombie" and not crawler:
		n = "attack_bite"
	var spd := 1.25 if def["anims"] == "zombie" else 1.1
	_atk_len = _replay(n, 0.12, spd)
	_atk_hits = [0.45]
	if n == "attack_flurry":
		_atk_hits = [0.3, 0.48, 0.66]
	elif n == "attack_pounce":
		_atk_hits = [0.42]
	_atk_dmg = def["dmg"] / (_atk_hits.size() * 0.7 if _atk_hits.size() > 1 else 1.0)
	if def["voice"] == "groan" and randf() < 0.7:
		Game.snd("snarl", global_position + Vector3.UP * height * 0.8, -5.0, clampf(1.3 / scale_k, 0.7, 1.4), 0.12, 0.15)
	if arms_lost >= 2:
		_atk_dmg *= 0.6
	_set_cd("attack", _atk_len + randf_range(0.1, 0.6))


func _attack_tick(p: Player, dist: float) -> void:
	var frac := _t / maxf(_atk_len, 0.01)
	while not _atk_hits.is_empty() and frac >= _atk_hits[0]:
		_atk_hits.pop_front()
		var to := p.global_position - global_position
		var in_front := Vector3(to.x, 0, to.z).normalized().dot(_forward()) > 0.2
		if dist < def["reach"] * 1.35 and in_front and absf(to.y) < height + 1.0:
			p.take_damage(_atk_dmg, global_position)
			Game.hud.splatter(_atk_dmg / 30.0)
			Game.snd("crunch_quick", p.global_position, -2.0, 0.9)
			if def["mass"] >= 4.0:
				p.velocity += Vector3(to.x, 0, to.z).normalized() * 9.0 + Vector3.UP * 3.0
		else:
			Game.snd("rocket", global_position + Vector3.UP, -16.0, 2.2)
	if _t >= _atk_len:
		state = "chase"


# ------------------------------------------------------------------ specials
func _hand_pos() -> Vector3:
	for n in ["hand_r", "mixamorig_RightHand"]:
		var b := _bone(n)
		if b >= 0:
			return skel.global_transform * skel.get_bone_global_pose(b).origin
	return global_position + Vector3.UP * height * 0.8


func _head_pos() -> Vector3:
	var b: int = parts["head"]["bone"] if parts.has("head") else -1
	if b >= 0:
		return skel.global_transform * skel.get_bone_global_pose(b).origin
	return global_position + Vector3.UP * height


func _lead(p: Player, from: Vector3, speed: float) -> Vector3:
	var target := p.global_position + Vector3.UP * 1.2
	var t := from.distance_to(target) / speed
	return target + p.velocity * t * 0.6


func _start_bolt(p: Player, dist: float) -> void:
	state = "cast"
	_t = 0.0
	var lob := randf() < 0.3 and dist > 8.0
	_special_t = _replay("lob" if lob else "bolt", 0.1, 1.0)
	_cast_kind = 1 if lob else 0
	_atk_hits = [0.55]
	_set_cd("bolt", randf_range(1.8, 3.2))


func _try_raise() -> bool:
	var best: Enemy = null
	var bd := 20.0
	for c in get_tree().get_nodes_in_group("corpses"):
		if is_instance_valid(c) and c.can_revive():
			var d: float = c.global_position.distance_to(global_position)
			if d < bd:
				bd = d
				best = c
	_set_cd("cast", randf_range(8.0, 12.0))
	state = "cast"
	_t = 0.0
	_cast_target = best
	_cast_kind = 2
	_special_t = 2.4
	_atk_hits = [0.75]
	_replay("cast_in", 0.15)
	Game.snd("shriek", global_position, -2.0, 0.6)
	if _cast_line == null:
		_cast_line = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.05
		c.bottom_radius = 0.05
		c.height = 1.0
		c.material = Game.flat_mat(Color(0.3, 1.0, 0.25, 0.8), 6.0, 0.5, true)
		_cast_line.mesh = c
		_cast_line.top_level = true
		add_child(_cast_line)
	return true


func _cast_tick(delta: float, p: Player) -> void:
	_face_to(p.global_position if _cast_target == null else _cast_target.global_position, delta, 5.0)
	var kind := _cast_kind
	if kind == 2:
		if _t > 0.5 and ap.current_animation != "cast_hold":
			_play("cast_hold", 0.1)
		if is_instance_valid(_cast_target):
			var a := _hand_pos()
			var b := _cast_target.global_position + Vector3.UP * 0.4
			_cast_line.visible = true
			var len := a.distance_to(b)
			var dir := (b - a) / maxf(len, 0.01)
			var x := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
			_cast_line.global_transform = Transform3D(Basis(x * randf_range(0.6, 1.6), dir * len, x.cross(dir)), (a + b) * 0.5)
			if randf() < 0.3:
				Gore.fire_puff(b, 0.4, 3, Color(0.3, 1.0, 0.25))
	var frac := _t / maxf(_special_t, 0.01)
	if not _atk_hits.is_empty() and frac >= _atk_hits[0]:
		_atk_hits.pop_front()
		match kind:
			0:
				var from := _hand_pos()
				var pr := Projectile.new()
				pr.kind = "bolt"
				pr.from_player = false
				Gore.root().add_child(pr)
				pr.launch(from, (_lead(p, from, 21.0) - from).normalized())
				Game.snd("fireball", from, -4.0, 1.3)
			1:
				var from := _hand_pos() + Vector3.UP * 0.5
				var pr := Projectile.new()
				pr.kind = "lob"
				pr.from_player = false
				Gore.root().add_child(pr)
				pr.launch(from, Props.ballistic(from, p.global_position, maxf(from.y, p.global_position.y) + 4.0, 16.0))
				Game.snd("fireball", from, -4.0, 0.8)
			2:
				if is_instance_valid(_cast_target) and _cast_target.can_revive():
					_cast_target.revive()
					Game.hud.hint("A necromancer is raising the dead", 2.5)
				else:
					for i in 2:
						var s := FlyingSkull.spawn(global_position + Vector3.UP * (height + 1.0) + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))
						s.wake()
				Game.snd("bigroar", global_position, -6.0, 1.6)
				_play("cast_out", 0.1)
	if _t >= _special_t:
		state = "chase"
		_cast_target = null
		if _cast_line:
			_cast_line.visible = false


func _start_throw(p: Player) -> void:
	state = "cast"
	_t = 0.0
	_cast_kind = 3
	_special_t = _replay(_pick("throw"), 0.15, 1.0)
	_atk_hits = [0.5]
	_set_cd("throw", randf_range(5.0, 8.0))
	_say(0.0)
	# throw is resolved here instead of _cast_tick kinds to keep caster logic separate
	var tw := create_tween()
	tw.tween_interval(_special_t * 0.5)
	tw.tween_callback(func():
		if dead or p == null:
			return
		var from := _hand_pos() + Vector3.UP * 0.6
		var pr := Projectile.new()
		pr.kind = "meat"
		pr.from_player = false
		Gore.root().add_child(pr)
		var target := p.global_position + p.velocity * 0.5
		pr.launch(from, Props.ballistic(from, target, maxf(from.y, target.y) + 3.5, 16.0))
		Gore.burst(from, Vector3.UP, 15, 0.6, 0))


func _start_vomit() -> void:
	state = "vomit"
	_t = 0.0
	_special_t = _replay(_pick("roar"), 0.2, 1.1)
	_set_cd("vomit", randf_range(6.0, 9.0))
	Game.snd("gurgle", global_position, 4.0, 0.5)


func _vomit_tick(_delta: float, p: Player) -> void:
	var frac := _t / maxf(_special_t, 0.01)
	if frac > 0.25 and frac < 0.75 and _ready_cd("glob"):
		_set_cd("glob", 0.05)
		var from := _head_pos() + _forward() * 0.6 * scale_k
		var dir := (p.global_position + Vector3.UP - from).normalized()
		dir = (dir + Vector3(randf_range(-0.15, 0.15), randf_range(0.0, 0.25), randf_range(-0.15, 0.15))).normalized()
		var pr := Projectile.new()
		pr.kind = "vomit"
		pr.from_player = false
		Gore.root().add_child(pr)
		pr.launch(from, dir * randf_range(13.0, 17.0))
	if _t >= _special_t:
		state = "chase"


func _start_teleport() -> void:
	state = "teleport"
	_t = 0.0
	_set_cd("teleport", randf_range(4.5, 7.0))
	_smoke()
	model.visible = false
	Game.snd("shriek", global_position, 0.0, 0.7)


func _teleport_arrive(p: Player) -> void:
	var back := p.global_basis.z
	back.y = 0
	back = back.normalized().rotated(Vector3.UP, randf_range(-0.9, 0.9))
	var target := p.global_position + back * randf_range(3.5, 5.0)
	var down := Game.world_ray(target + Vector3.UP * 3.0, target + Vector3.DOWN * 6.0)
	var side := Game.world_ray(p.global_position + Vector3.UP, target + Vector3.UP)
	if not down.is_empty() and side.is_empty():
		global_position = down.position + Vector3.UP * 0.1
	model.visible = true
	_smoke()
	state = "chase"
	_face_to(p.global_position, 1.0, 100.0)
	_set_cd("attack", 0.0)
	Game.snd("scream", global_position, 2.0, 0.6)


func _smoke() -> void:
	var p := Gore._particles(global_position + Vector3.UP * height * 0.5, Gore.smoke_quad, 18, 1.2, Vector3.UP, 180.0, 1.0, 4.0, -1.0, 1.0, 2.5)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.02, 0.0, 0.02, 0.9))
	ramp.set_color(1, Color(0.05, 0.0, 0.0, 0.0))
	p.color_ramp = ramp


func _fly_logic(delta: float, p: Player, to_p: Vector3, dist: float) -> void:
	if not awake:
		_play(_pick("fly"))
		velocity = velocity.lerp(Vector3.ZERO, delta)
		return
	_orbit += delta * 0.5
	match state:
		"swoop":
			var target := p.global_position + Vector3.UP * 1.1
			var dir := (target - global_position).normalized()
			velocity = velocity.lerp(dir * 18.0, minf(4.0 * delta, 1.0))
			_face_to(target, delta, 10.0)
			if global_position.distance_to(target) < 2.0:
				if def.get("grab", false) and _ready_cd("grab") and p.grabbed_by == null and randf() < 0.55:
					state = "carry"
					_t = 0.0
					_carry_hp = hp
					p.grabbed_by = self
					_set_cd("grab", 12.0)
					pass
					Game.snd("scream", global_position, 4.0, 0.9)
				else:
					p.take_damage(def["dmg"], global_position)
					Game.hud.splatter(0.4)
					state = "retreat"
					_t = 0.0
			elif _t > 2.5:
				state = "retreat"
				_t = 0.0
		"carry":
			velocity = velocity.lerp(Vector3(sin(_t * 2.0) * 3.0, 7.5, cos(_t * 1.6) * 3.0), minf(3.0 * delta, 1.0))
			if _t > 1.9 or hp < _carry_hp - 30.0:
				p.grabbed_by = null
				state = "retreat"
				_t = 0.0
				Game.snd("shriek", global_position, 0.0, 1.2)
		"hurt":
			velocity = velocity.lerp(Vector3.ZERO, minf(3.0 * delta, 1.0))
			if _t >= _special_t:
				state = "chase"
		_:
			var hover := p.global_position + Vector3(cos(_orbit), 0, sin(_orbit)) * 9.0 + Vector3.UP * 7.0
			var dir := hover - global_position
			velocity = velocity.lerp(dir.limit_length(1.0) * def["speed"], minf(1.5 * delta, 1.0))
			_face_to(p.global_position, delta, 4.0)
			_play(_pick("fly"))
			if state == "retreat" and _t > 1.4:
				state = "chase"
			if state == "chase" and _ready_cd("swoop") and _los and dist < 30.0:
				state = "swoop"
				_t = 0.0
				_set_cd("swoop", randf_range(3.0, 5.0))
				_replay(_pick("attack"), 0.1, 1.2)
				Game.snd("scream", global_position, 0.0, 1.1)


# ------------------------------------------------------------------ damage
func take_hit(part: String, dmg: float, pos: Vector3, dir: Vector3, src: Dictionary) -> bool:
	if gibbed:
		return false
	var was_dead := dead
	wake()
	dmg *= def.get("armor", 1.0) if part != "head" else 1.0
	var weapon: String = src.get("weapon", "")
	var sever: float = src.get("sever", 1.0)
	var explosive: bool = src.get("explosive", false)
	var beam: bool = src.get("beam", false)
	var amount := clampi(int(dmg * 1.9), 8, 64)
	if not beam or randf() < 0.3:
		Gore.burst(pos, (dir + Vector3(randf_range(-0.3, 0.3), 0.3, randf_range(-0.3, 0.3))).normalized(), amount, clampf(dmg / 20.0, 0.5, 1.9), 2 if dmg < 20.0 else 4)
		# exit wound: blood sprays out the far side too
		Gore.spray(pos + dir * 0.25, dir, clampi(amount / 2, 6, 30), clampf(dmg / 25.0, 0.6, 1.6))
	Game.snd("squelch", pos, -10.0, 1.0, 0.2, 0.04)
	if beam:
		_beam_burn = minf(_beam_burn + dmg / max_hp, 1.0)
		_desiccate_tint()

	if part != "" and parts.has(part):
		var pi: Dictionary = parts[part]
		pi["dmg"] += dmg * sever
		var thr: float = max_hp * SEVER_FRAC.get(pi["kind"], 1.0)
		if pi["sever"] and not pi["cut"] and (pi["dmg"] >= thr or (was_dead and pi["dmg"] >= thr * 0.5)):
			_sever(part, dir, dmg)
	if was_dead:
		corpse_hp -= dmg
		var knock: float = src.get("knock", 0.0)
		velocity += dir * knock * 0.4
		set_physics_process(true)
		if corpse_hp <= 0.0:
			gib(dir, 1.0)
		return false
	var mult := 2.0 if part == "head" else 1.0
	hp -= dmg * mult
	var knock2: float = src.get("knock", 0.0)
	if knock2 > 0.0:
		velocity += (dir * knock2 + Vector3.UP * knock2 * 0.25) / def["mass"]
		if knock2 / def["mass"] > 8.0 and state in ["chase", "attack", "idle"]:
			state = "hurt"
			_t = 0.0
			_special_t = 0.6
			_replay(_pick("knock"), 0.08)
	if hp <= 0.0:
		_die(part, dir, -hp, weapon, explosive, beam)
		return true
	if dmg > max_hp * 0.18 and state in ["chase", "idle"] and _ready_cd("flinch") and def["mass"] < 5.0:
		_set_cd("flinch", 1.2)
		state = "hurt"
		_t = 0.0
		_special_t = 0.35
		_replay(_pick("hit"), 0.06, 1.3)
	return false


func take_explosion(center: Vector3, radius: float, damage: float, knock: float) -> void:
	if gibbed:
		return
	var d := aim_point().distance_to(center)
	if d > radius * 1.2:
		return
	var f := clampf(1.0 - d / (radius * 1.2), 0.0, 1.0)
	var dir := (aim_point() - center).normalized()
	var dmg := damage * f
	velocity += (dir * knock + Vector3.UP * knock * 0.6) * f / def["mass"]
	set_physics_process(true)
	# blow random limbs off
	for k in parts:
		var pi: Dictionary = parts[k]
		if pi["sever"] and not pi["cut"] and randf() < f * 0.55 * (dmg / max_hp + 0.3):
			_sever(k, dir, dmg)
	if dead:
		corpse_hp -= dmg
		if corpse_hp <= 0.0 or f > 0.5:
			gib(dir, 1.0 + f)
		return
	hp -= dmg
	wake()
	if hp <= 0.0:
		_die("", dir, -hp + (max_hp if f > 0.6 else 0.0), "explosion", true, false)


func _sever(part: String, dir: Vector3, dmg: float) -> void:
	var pi: Dictionary = parts[part]
	if pi["cut"]:
		return
	pi["cut"] = true
	var b: int = pi["bone"]
	var already: Array = []
	for k in parts:
		var o: Dictionary = parts[k]
		if o["cut"] and k != part:
			already.append(o["bone"])
		if not o["cut"] and _is_descendant(o["bone"], b):
			o["cut"] = true
			o["area"].queue_free()
	var vel := dir * randf_range(4.0, 9.0) + Vector3.UP * randf_range(3.0, 6.0) + velocity * 0.5
	var head_burst: bool = pi["kind"] == "head" and randf() < 0.5
	if head_burst:
		_burst_head(dir)
	else:
		Gore.limb(scene_res, model, skel, b, vel, already)
	mod.set_scale_of(b, 0.0)
	Gore.stump(skel, b, height * 0.035 / (skel.global_transform.basis.get_scale().x), 5.0 if pi["kind"] == "head" else 3.5)
	var at := skel.global_transform * skel.get_bone_global_pose(b).origin
	Gore.burst(at, dir + Vector3.UP * 0.5, 70, 1.5, 6)
	Gore.spray(at, (dir + Vector3.UP * 0.6).normalized(), 24, 1.3)
	Game.add_score(40 if pi["kind"] == "head" else 20)
	Game.snd("bone_snap", at, 0.0, randf_range(0.8, 1.2))
	Game.snd("splat", at, -2.0)
	pi["area"].queue_free()
	var p := _player()
	if p and p.global_position.distance_to(at) < 3.5:
		Game.hud.splatter(0.7)
	match pi["kind"]:
		"head":
			pass
			Game.hitstop(0.06)
			if not dead:
				hp = 0.0
				_die("head", dir, 0.0, "", false, false, true)
		"arm":
			arms_lost += 1
			if not dead:
				pass
		"leg":
			legs_lost += 1
			if not dead:
				pass
				if def["anims"] in ["zombie", "caster"] and not crawler:
					crawler = true
					var body := get_node("Body") as CollisionShape3D
					var cap := body.shape as CapsuleShape3D
					cap = cap.duplicate()
					cap.height = cap.radius * 2.0 + 0.1
					body.shape = cap
					body.position.y = cap.height * 0.5
					state = "hurt"
					_t = 0.0
					_special_t = 0.5
					_play(_pick("crawl"), 0.3)
		"wing":
			if flyer and not dead:
				flyer = false
				pass
				state = "chase"
				velocity.y = 0.0


func _burst_head(dir: Vector3) -> void:
	var at := _head_pos()
	Gore.burst(at, Vector3.UP, 60, 1.6, 5)
	Gore.mist(at, 1.4, 14)
	for i in 6:
		Gore.meat(at, dir * randf_range(2, 6) + Vector3(randf_range(-3, 3), randf_range(2, 7), randf_range(-3, 3)), randf_range(0.04, 0.09), randf() < 0.3)
	var sk: Node3D = Game.scene("res://assets/bm/skulls/skull_0%d.glb" % randi_range(1, 8)).instantiate()
	var rb := RigidBody3D.new()
	rb.collision_layer = Game.L_GIB
	rb.collision_mask = Game.L_WORLD
	rb.add_to_group("gibs")
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.1 * scale_k
	cs.shape = sh
	rb.add_child(cs)
	rb.add_child(sk)
	sk.scale = Vector3.ONE * scale_k * (1.0 if def["rig"] == "ue" else 1.6)
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = Game.flat_mat(Color(0.4, 0.0, 0.0, 0.55), 0.0, 0.2)
	Gore.root().add_child(rb)
	rb.global_position = at
	rb.linear_velocity = dir * 6.0 + Vector3.UP * 6.0
	rb.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
	Gore.trail(rb, 2.0)
	Gore._track(Gore.limbs, rb, Gore.MAX_LIMBS)


func _is_descendant(bone: int, ancestor: int) -> bool:
	var b := skel.get_bone_parent(bone)
	while b >= 0:
		if b == ancestor:
			return true
		b = skel.get_bone_parent(b)
	return false


func _die(part: String, dir: Vector3, overkill: float, weapon: String, explosive: bool, beam: bool, from_sever := false) -> void:
	if dead:
		return
	dead = true
	state = "dead"
	_corpse_t = 0.0
	if _shadow:
		_shadow.visible = false
	if def["voice"] == "groan" and not beam:
		Game.snd("death", global_position + Vector3.UP * height * 0.7, -3.0, clampf(1.2 / scale_k, 0.7, 1.3), 0.1, 0.12)
	Game.enemy_killed(self)
	_counted = true
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = Game.L_WORLD
	if _cast_line:
		_cast_line.visible = false
	# the body empties onto the floor
	var under := Game.world_ray(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 2.0)
	if under:
		Gore.decal(under.position, under.normal, randf_range(1.8, 3.0) * clampf(height / 1.8, 0.8, 2.5))
	var p := _player()
	if p and p.grabbed_by == self:
		p.grabbed_by = null
	if model:
		model.visible = true
	_drop_loot()
	if def.get("bloat", false):
		_belly_burst()
		return
	if beam:
		_desiccate()
		return
	# bodies come apart only when something truly tears them apart: blasts, or a point-blank
	# slug / scatter that does well over their whole health. Everything else drops and bleeds.
	var gib_now := (explosive and overkill > max_hp * 0.3) or overkill > max_hp * 1.4
	if gib_now:
		gib.call_deferred(dir, 1.3)
		return
	if part == "head" and not from_sever and parts.has("head") and not parts["head"]["cut"]:
		_sever("head", dir, 50.0)
	var headless: bool = parts.has("head") and parts["head"]["cut"]
	if headless and def["anims"] == "zombie" and not crawler and randf() < 0.45:
		_headless_t = randf_range(1.6, 2.8)
		_play("run_frenzy", 0.1, 1.3)
		velocity = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 4.0
		pass
	else:
		_fall()
	_say(-2.0)


func _fall() -> void:
	if crawler:
		ap.pause()
	else:
		_replay(_pick("death"), 0.15, randf_range(0.9, 1.2))
	add_to_group("corpses")


func _corpse_physics(delta: float) -> void:
	_corpse_t += delta
	if _headless_t > 0.0:
		_headless_t -= delta
		velocity.x = velocity.x
		if randf() < 0.05:
			velocity = velocity.rotated(Vector3.UP, randf_range(-1.2, 1.2))
		_face_to(global_position + velocity, delta, 5.0)
		velocity.y -= 22.0 * delta
		move_and_slide()
		if _headless_t <= 0.0 or is_on_wall():
			_headless_t = 0.0
			_fall()
		return
	velocity.y -= 22.0 * delta
	velocity.x = move_toward(velocity.x, 0.0, 6.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 6.0 * delta)
	move_and_slide()
	if is_on_floor() and velocity.length() < 0.3 and _corpse_t > 3.0:
		set_physics_process(false)
		get_tree().create_timer(70.0).timeout.connect(_rot_away)


func _rot_away() -> void:
	if not is_instance_valid(self) or not dead or gibbed:
		return
	remove_from_group("corpses")
	var tw := create_tween()
	tw.tween_property(self, "global_position:y", global_position.y - 1.2, 6.0)
	tw.tween_callback(queue_free)


func can_revive() -> bool:
	return dead and not gibbed and _headless_t <= 0.0 and parts.has("head") and not parts["head"]["cut"] \
		and def["anims"] in ["zombie"] and not is_instance_valid(_pinned) and _beam_burn < 0.5


func revive() -> void:
	dead = false
	gibbed = false
	hp = max_hp * 0.6
	add_to_group("enemies")
	remove_from_group("corpses")
	collision_layer = Game.L_ENEMY
	collision_mask = Game.L_WORLD | Game.L_PLAYER | Game.L_ENEMY
	set_physics_process(true)
	if _counted:
		Game.kills = maxi(Game.kills - 1, 0)
		_counted = false
	else:
		Game.total_enemies += 1
	Game.hud.update_kills()
	Gore.fire_puff(global_position + Vector3.UP * 0.5, 1.2, 14, Color(0.3, 1.0, 0.25))
	if crawler:
		state = "chase"
	else:
		_rise()
	awake = true


func gib(dir: Vector3, power := 1.0) -> void:
	if gibbed:
		return
	gibbed = true
	Game.gibs_made += 1
	if not dead:
		dead = true
		Game.enemy_killed(self)
		remove_from_group("enemies")
		_drop_loot()
	remove_from_group("corpses")
	remove_from_group("damageable")
	var center := aim_point()
	var big := clampf(height / 1.8, 0.6, 3.0)
	var already: Array = []
	for k in parts:
		if parts[k]["cut"]:
			already.append(parts[k]["bone"])
	var flung := 0
	for k in parts:
		var pi: Dictionary = parts[k]
		if pi["sever"] and not pi["cut"] and flung < 4 and (pi["kind"] == "head" or randf() < 0.6):
			pi["cut"] = true
			var v := (dir * 0.6 + Vector3(randf_range(-1, 1), randf_range(0.6, 1.4), randf_range(-1, 1))).normalized() * randf_range(6.0, 13.0) * power
			Gore.limb(scene_res, model, skel, pi["bone"], v, already)
			already.append(pi["bone"])
			flung += 1
	Gore.chunks(center, int(10 * big), power * 1.1, 0.12 * sqrt(big))
	Gore.gib_spray(center, dir, power * big)
	Gore.burst(center, Vector3.UP, 90, 2.0 * power, 10)
	Gore.fountain(center, dir, 1.1 * big)
	Gore.mist(center, 2.0 * big, 14)
	for i in 10:
		Gore.splat_ray(center, Vector3(randf_range(-1, 1), randf_range(-0.6, 0.4), randf_range(-1, 1)).normalized(), 6.0 * big, randf_range(1.0, 2.2) * big)
	Game.snd("crunch_splat", center, 4.0, 0.9)
	Game.snd("bone_snap", center, 0.0, 0.7)
	var p := _player()
	if p and p.global_position.distance_to(center) < 5.0:
		Game.hud.splatter(1.2)
	pass
	queue_free()


func _belly_burst() -> void:
	gibbed = true
	remove_from_group("damageable")
	var center := global_position + Vector3.UP * height * 0.45
	Gore.green_burst(center, 120, 2.0)
	Gore.burst(center, Vector3.UP, 120, 2.2, 10)
	Gore.chunks(center, 22, 1.6, 0.2)
	Game.snd("crunch_splat_2", center, 8.0, 0.6)
	Game.snd("gurgle", center, 6.0, 0.5)
	pass
	var p := _player()
	if p and p.global_position.distance_to(center) < 7.0:
		Game.hud.splatter(1.4, Color(0.3, 0.45, 0.05))
	var already: Array = []
	for k in ["head", "arm_l", "arm_r", "thigh_l", "thigh_r"]:
		if parts.has(k) and not parts[k]["cut"]:
			parts[k]["cut"] = true
			Gore.limb(scene_res, model, skel, parts[k]["bone"], Vector3(randf_range(-6, 6), randf_range(5, 10), randf_range(-6, 6)), already)
			already.append(parts[k]["bone"])
	var pd := Projectile.AcidPuddle.new()
	pd.radius = 5.0
	pd.time_left = 7.0
	Gore.root().add_child(pd)
	pd.global_position = global_position
	var hz := Props.Hazard.new()
	hz.kind = "toxic"
	hz.dps = 8.0
	hz.surface_y = global_position.y + 3.0
	Gore.root().add_child(hz)
	hz.global_position = global_position + Vector3.UP
	hz.setup(Vector3(9, 3, 9))
	get_tree().create_timer(7.0).timeout.connect(hz.queue_free)
	Gore.decal(global_position + Vector3.UP * 0.2, Vector3.UP, 7.0, Color(0.3, 0.42, 0.05, 0.95))
	for i in randi_range(3, 4):
		var off := Vector3(randf_range(-2.5, 2.5), 0.2, randf_range(-2.5, 2.5))
		var z := Enemy.spawn("walker", global_position + off, randf() * TAU, "rise")
		z.max_hp = 40.0
		z.hp = 40.0
	queue_free()


func _desiccate_tint() -> void:
	if _beam_burn < 0.15:
		return
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = Game.flat_mat(Color(0.12, 0.08, 0.06, clampf(_beam_burn, 0.0, 0.85)), 0.0, 0.9)


func _desiccate() -> void:
	gibbed = true
	remove_from_group("damageable")
	_beam_burn = 1.0
	_desiccate_tint()
	pass
	_replay(_pick("death"), 0.1, 1.6)
	for pn in parts:
		if is_instance_valid(parts[pn]["area"]):
			parts[pn]["area"].queue_free()
	var tw := create_tween()
	tw.tween_property(model, "scale", model.scale * Vector3(0.85, 0.75, 0.85), 1.0)
	tw.tween_callback(func():
		var c := aim_point()
		var p := Gore._particles(c, Gore.smoke_quad, 30, 1.6, Vector3.UP, 180.0, 0.5, 3.0, 1.0, 0.8, 2.0)
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.25, 0.2, 0.17, 0.8))
		ramp.set_color(1, Color(0.2, 0.18, 0.15, 0.0))
		p.color_ramp = ramp
		for i in 8:
			Gore.meat(c, Vector3(randf_range(-3, 3), randf_range(1, 5), randf_range(-3, 3)), randf_range(0.05, 0.1), true)
		Game.snd("bone_snap", c, 0.0, 0.6)
		queue_free())


func melt() -> void:
	if gibbed:
		return
	if not dead:
		dead = true
		Game.enemy_killed(self)
		remove_from_group("enemies")
	gibbed = true
	remove_from_group("damageable")
	remove_from_group("corpses")
	Gore.fire_puff(global_position + Vector3.UP, height * 0.6, 24)
	Game.snd("fire_medium", global_position, 4.0)
	Game.snd(def["voice"], global_position, 2.0, 1.4)
	Gore.chunks(global_position + Vector3.UP, 5, 1.0)
	queue_free()


func _drop_loot() -> void:
	var p := _player()
	if p == null:
		return
	var at := global_position + Vector3.UP * 0.2
	var wd: String = def.get("weapon_drop", "")
	if wd != "" and not p.weapons.owned.has(wd):
		_drop(Pickup.make("weapon", wd), at)
	var n: int = def.get("loot", 1)
	for i in n:
		if randf() > def["drop"]:
			continue
		var r := randf()
		var cur := p.weapons.current
		if r < 0.4 and cur != "":
			_drop(Pickup.make("ammo", WeaponSystem.DEFS[cur]["ammo"]), at)
		elif r < 0.62:
			_drop(Pickup.make("health", "vial" if def["mass"] < 3.0 else "heart"), at)
		elif r < 0.82:
			_drop(Pickup.make("armor", "shard"), at)
		else:
			var kinds := []
			for id in p.weapons.owned:
				kinds.append(WeaponSystem.DEFS[id]["ammo"])
			_drop(Pickup.make("ammo", kinds.pick_random()), at)


func _drop(pk: Pickup, at: Vector3) -> void:
	Gore.root().add_child(pk)
	var off := Vector3(randf_range(-1.2, 1.2), 0.0, randf_range(-1.2, 1.2))
	var hit := Game.world_ray(at + off + Vector3.UP * 1.5, at + off + Vector3.DOWN * 8.0)
	pk.global_position = hit.position if hit else at + off


# ------------------------------------------------------------------ hook / stake hooks
func yank(to: Vector3) -> bool:
	if dead or def["mass"] > 1.5:
		return false
	var dir := (to - global_position)
	velocity = dir.normalized() * minf(dir.length() * 2.2, 22.0) + Vector3.UP * 5.0
	state = "hurt"
	_t = 0.0
	_special_t = 0.7
	_replay(_pick("knock"), 0.05)
	pass
	return true


func pin(stake: Node3D) -> void:
	_pinned = stake
	set_physics_process(true)
	remove_from_group("corpses")
	pass


func carry_to(pos: Vector3, vel: Vector3) -> void:
	var back := vel.normalized()
	global_position = pos - back * 0.35 - Vector3.UP * height * 0.6
	_face_to(global_position - back, 1.0, 100.0)


func unpin() -> void:
	_pinned = null
	set_physics_process(true)
	add_to_group("corpses")
