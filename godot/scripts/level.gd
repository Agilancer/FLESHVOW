extends Node3D
## FLESHVOW — one long vertical descent and ascent, built entirely in code.
##   A  The Charnel Gate      ossuary hall, balconies, the dead get up          (y 0)
##   B  The Rot Fen          toxic drowned cavern, islands, bloaters            (y -12)
##      The Gullet           launch pad fires you 50 m up a shaft
##   C  The Rendering Foundry lava channels, the grinder, catwalks, necromancers (y 40-56)
##      The Chimney          launch pad fires you out into the night sky
##   D  The Frostbitten Belfry floating ruins, harpies, the great bell         (y 92-112)
##   E  The Maw of Fleshvow   boss arena: the Gravehart Hydra                   (y 40)

const START := Vector3(0, 0.1, 96)
const MAW_C := Vector3(90, 40, -150)

var boss: BossHydra
var sun: DirectionalLight3D
var _encounters: Array = []
var _enc_tick := 0.0
var _t := 0.0
var _scroll_mats: Array[StandardMaterial3D] = []
var _rollers: Array[Node3D] = []
var _bell: Node3D
var _bell_swing := 0.0
var _ash: CPUParticles3D
var _motes: CPUParticles3D
var _mote_zone := ""
## zone -> [colour, gravity, scale, amount ratio]
const MOTES := {
	"gate": [Color(0.55, 0.42, 0.3), Vector3(0.1, -0.05, 0.05), 0.6, 0.5],
	"fen": [Color(0.35, 0.7, 0.18), Vector3(0.05, 0.25, 0.0), 0.9, 1.0],
	"foundry": [Color(1.0, 0.42, 0.1), Vector3(0.2, 1.4, 0.1), 0.7, 1.0],
	"belfry": [Color(0.5, 0.45, 0.55), Vector3(0.6, -0.15, 0.2), 0.5, 0.4],
	"maw": [Color(1.0, 0.12, 0.05), Vector3(0.0, 1.1, 0.0), 0.8, 1.0],
}
var _gate_in: Props.Barrier
var _gate_out: Props.Barrier
var _maw_bridge: Node3D
var _hall_sleepers: Array = []

var M := {}


func _ready() -> void:
	Game.level = self
	Game.reset_run()
	Game.boss_dead = false
	Game.zone = ""
	Game.start_msec = Time.get_ticks_msec()
	Gore.reset()
	_materials()
	_environment()
	_build_gate()
	_build_fen()
	_build_foundry()
	_build_belfry()
	_build_maw()
	_spawn_player()
	_auto_lights()
	add_child(PostFx.new())
	Game.play_drone(true)
	var tool_run := false
	for a in ["--playtest", "--probe", "--shots"]:
		tool_run = tool_run or a in OS.get_cmdline_user_args()
	if tool_run:
		Game.mode = "horde" if "--horde" in OS.get_cmdline_user_args() else "campaign"
	if Game.mode == "horde":
		_setup_horde_mode()
	else:
		_populate_gate()
	Game.set_zone("gate")
	if "--playtest" in OS.get_cmdline_user_args():
		add_child(load("res://tools/playtest.gd").new())
	if "--probe" in OS.get_cmdline_user_args():
		add_child(load("res://tools/probe.gd").new())
	if "--shots" in OS.get_cmdline_user_args():
		add_child(load("res://tools/shots.gd").new())
	if not tool_run or "--touch" in OS.get_cmdline_user_args():
		add_child(TouchControls.new())
	if not tool_run:
		var menu := Menu.new()
		add_child(menu)


# =====================================================================  API used by the player
func toxic_height(pos: Vector3) -> float:
	if pos.y < 0.0 and absf(pos.x) < 40.0 and pos.z > -30.0 and pos.z < 26.0:
		return -11.0
	return -1000.0


func kill_height(pos: Vector3) -> float:
	if pos.x > 42.0:
		if Vector2(pos.x - MAW_C.x, pos.z - MAW_C.z).length() < 34.0:
			return 25.0
		return 70.0
	if pos.z < -96.5:
		return 75.0
	return -40.0


func on_player_respawn() -> void:
	var w := Game.player.weapons
	if w.ammo["bullets"] < 60:
		w.add_ammo("bullets", 60 - w.ammo["bullets"])
	if w.owned.has("scatter") and w.ammo["shells"] < 8:
		w.add_ammo("shells", 8 - w.ammo["shells"])
	Game.callout("AGAIN", Color(0.8, 0.05, 0.02))


# =====================================================================  setup
func _materials() -> void:
	M["wall"] = Game.mat("cata_wall", 4.0)
	M["wall3"] = Game.mat("cata_wall3", 4.0)
	M["floor"] = Game.mat("cata_floor", 3.0)
	M["floor3"] = Game.mat("cata_floor3", 3.0)
	M["roof"] = Game.mat("cata_roof", 4.0)
	M["bones"] = Game.mat("cata_bones", 3.0)
	M["skulls"] = Game.mat("skulls_a", 2.5)
	M["skulls_b"] = Game.mat("skulls_b", 3.0)
	M["niches"] = Game.mat("niches", 4.0)
	M["femurs"] = Game.mat("femurs", 2.5)
	M["bone"] = Game.mat("bone", 3.0)
	var iron: StandardMaterial3D = Game.mat("rust_1", 1.5, Color(0.36, 0.33, 0.32), 0.42).duplicate()
	iron.metallic = 0.75
	iron.metallic_specular = 0.6
	M["iron"] = iron
	var door := StandardMaterial3D.new()
	door.albedo_texture = Game.tex("door_iron_c")
	door.normal_enabled = true
	door.normal_texture = Game.tex("door_iron_d")
	door.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	door.alpha_scissor_threshold = 0.5
	door.roughness = 0.75
	door.uv1_scale = Vector3(0.539, 0.984, 1.0)
	door.uv1_offset = Vector3(0.2305, 0.006, 0.0)
	door.albedo_color = Color(0.85, 0.78, 0.72)
	M["door"] = door
	var sigil := StandardMaterial3D.new()
	sigil.albedo_texture = Game.tex("blood_v_c")
	sigil.normal_enabled = true
	sigil.normal_texture = Game.tex("blood_v_d")
	sigil.roughness = 0.55
	sigil.emission_enabled = true
	sigil.emission = Color(0.35, 0.02, 0.01)
	sigil.emission_texture = Game.tex("blood_v_c")
	sigil.emission_energy_multiplier = 0.6
	M["sigil"] = sigil
	M["blood_floor"] = Game.mat("cata_blood", 4.0)
	M["mud"] = Game.mat("fen_1", 4.0, Color(0.7, 0.75, 0.6))
	M["moss"] = Game.mat("moss_1", 3.0, Color(0.75, 0.8, 0.7))
	M["seep"] = Game.mat("seep", 5.0)
	M["rough"] = Game.mat("wall_rough", 4.0, Color(0.6, 0.62, 0.55))
	M["rubble"] = Game.mat("rubble", 3.0)
	M["brick"] = Game.mat("ph_soot_brick", 4.0)
	M["burnt"] = Game.mat("ph_burnt_wall", 5.0)
	M["soot"] = Game.mat("soot", 4.0)
	M["rust"] = Game.mat("rust_1", 2.5, Color(0.85, 0.75, 0.68), 0.55)
	M["blood_v"] = Game.mat("blood_v", 3.0)
	M["snow"] = Game.mat("snowrock_1", 4.0, Color(0.85, 0.85, 0.92))
	M["frost"] = Game.mat("frost_1", 4.0, Color(0.85, 0.88, 0.95))
	M["basalt"] = Game.mat("basalt_1", 5.0, Color(0.6, 0.45, 0.42))
	M["ash"] = Game.mat("ash_1", 4.0)
	M["road_ash"] = Game.mat("road_ash", 4.0)
	M["lava"] = _flow_mat("basalt_1", Color(1.0, 0.32, 0.04), 3.2, 3.0, false)
	M["toxic"] = _flow_mat("fen_1", Color(0.2, 0.3, 0.07), 0.38, 5.0, true)
	M["blood_pool"] = _liquid_mat(Color(0.62, 0.02, 0.02), 0.35, 4.0)
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color(0.42, 0.3, 0.16)
	bronze.metallic = 0.85
	bronze.roughness = 0.38
	bronze.albedo_texture = Game.tex("rust_1_c")
	bronze.uv1_triplanar = true
	bronze.uv1_scale = Vector3.ONE * 0.4
	M["bronze"] = bronze
	M["red_glow"] = Game.flat_mat(Color(0.8, 0.02, 0.0), 4.0, 0.3)
	M["chain"] = Game.flat_mat(Color(0.11, 0.09, 0.08), 0.0, 0.92)
	M["dark"] = Game.flat_mat(Color(0.05, 0.04, 0.04), 0.0, 0.9)


## Emissive, scrolling liquid (lava, sludge, blood).
## Procedural churning blood: seamless noise albedo + matching normal map, scrolled in _process.
func _liquid_mat(color: Color, emit: float, tile: float) -> StandardMaterial3D:
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.012
	fn.fractal_octaves = 4
	fn.fractal_gain = 0.55
	fn.seed = 666
	var img := fn.get_seamless_image(256, 256)
	img.convert(Image.FORMAT_RGBA8)
	var nimg := img.duplicate() as Image
	for y in 256:
		for x in 256:
			var v := img.get_pixel(x, y).r
			v = clampf((v - 0.25) * 1.6, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.35 + v * 0.65, v * v * 0.25, v * v * 0.2))
	img.generate_mipmaps()
	nimg.bump_map_to_normal_map(5.0)
	nimg.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = color
	m.normal_enabled = true
	m.normal_texture = ImageTexture.create_from_image(nimg)
	m.normal_scale = 0.8
	m.emission_enabled = true
	m.emission = color
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = emit
	m.roughness = 0.05
	m.metallic = 0.35
	m.metallic_specular = 0.9
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / tile
	_scroll_mats.append(m)
	return m


## A real door from the door sprite, flush against a wall (normal = the way it faces).
func door(base: Vector3, normal: Vector3, width := 2.6) -> void:
	var h := width * 1.826
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(width, h)
	mi.mesh = q
	mi.material_override = M["door"]
	var z := normal.normalized()
	var x := Vector3.UP.cross(z).normalized()
	mi.transform = Transform3D(Basis(x, Vector3.UP, z), base + Vector3.UP * h * 0.5 + z * 0.03)
	add_child(mi)
	# stone threshold and an iron lintel lamp so it reads as a way somewhere
	box(base + z * 0.25 + Vector3.UP * 0.06, Vector3(width + 0.6, 0.12, 0.5) if absf(z.x) < 0.5 else Vector3(0.5, 0.12, width + 0.6), M["wall3"], false)


## Painted blood sigil on a wall or floor (single, untiled).
func sigil(center: Vector3, normal: Vector3, size: float) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	mi.mesh = pm
	mi.material_override = M["sigil"]
	var y := normal.normalized()
	var zz := Vector3.DOWN if absf(y.y) < 0.9 else Vector3.BACK
	var x := y.cross(zz).normalized()
	zz = x.cross(y)
	mi.transform = Transform3D(Basis(x, y, zz), center + y * 0.02)
	add_child(mi)


func _flow_mat(tex_name: String, color: Color, emit: float, tile: float, liquid: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var t := Game.tex(tex_name + "_c")
	m.albedo_texture = t
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_texture = t
	m.emission_energy_multiplier = emit
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / tile
	m.roughness = 0.08 if liquid else 0.6
	m.metallic = 0.3 if liquid else 0.0
	if liquid:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = 0.9
		var n := Game.tex(tex_name + "_d")
		if n:
			m.normal_enabled = true
			m.normal_texture = n
	_scroll_mats.append(m)
	return m


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.015, 0.008, 0.012)
	sm.sky_horizon_color = Color(0.22, 0.05, 0.03)
	sm.ground_horizon_color = Color(0.18, 0.04, 0.02)
	sm.ground_bottom_color = Color(0.01, 0.0, 0.0)
	sm.sun_angle_max = 8.0
	sm.sky_energy_multiplier = 0.8
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.53, 0.46)
	env.ambient_light_energy = 2.3
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.12
	env.tonemap_white = 9.0
	env.glow_enabled = true
	env.glow_intensity = 0.75
	env.glow_strength = 1.05
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_enabled = true
	env.ssao_intensity = 1.4
	env.ssao_radius = 1.2
	env.ssil_enabled = true
	env.ssil_intensity = 0.8
	env.fog_enabled = true
	env.fog_light_color = Color(0.3, 0.25, 0.21)
	env.fog_light_energy = 1.0
	env.fog_density = 0.0075
	env.fog_sky_affect = 0.6
	env.fog_height = -30.0
	env.fog_height_density = 0.0
	env.volumetric_fog_enabled = not Game.mobile
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color(0.25, 0.14, 0.08)
	env.volumetric_fog_length = 56.0
	env.volumetric_fog_anisotropy = 0.45
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.04
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.86
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	Game.env = env

	# a soft, shadowless key and a cool counter-fill: cheap "bounce light" that gives every
	# wall, pillar and enemy a lit side and a shaded side, so shapes read even far from torches
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52, 35, 0)
	key.light_color = Color(1.0, 0.8, 0.62)
	key.light_energy = 0.75
	key.light_specular = 0.35
	key.shadow_enabled = false
	key.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(key)
	Game.key_light = key
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(28, -150, 0)
	fill.light_color = Color(0.46, 0.57, 0.86)
	fill.light_energy = 0.55
	fill.light_specular = 0.1
	fill.shadow_enabled = false
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -60, 0)
	sun.light_color = Color(0.85, 0.62, 0.66)
	sun.light_energy = 0.7
	sun.shadow_enabled = not Game.mobile
	sun.directional_shadow_max_distance = 140.0
	sun.visible = false
	add_child(sun)

	_ash = CPUParticles3D.new()
	_ash.amount = 500
	_ash.lifetime = 7.0
	_ash.preprocess = 7.0
	_ash.local_coords = false
	_ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_ash.emission_box_extents = Vector3(24, 10, 24)
	_ash.gravity = Vector3(0.3, -0.7, 0.1)
	_ash.initial_velocity_max = 0.3
	_ash.direction = Vector3(1, 0, 0)
	_ash.spread = 180.0
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	var am := StandardMaterial3D.new()
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.albedo_color = Color(0.55, 0.48, 0.44, 0.55)
	am.vertex_color_use_as_albedo = true
	q.material = am
	_ash.mesh = q
	_ash.scale_amount_min = 0.5
	_ash.scale_amount_max = 1.6
	add_child(_ash)

	# glowing zone motes: dust, fen spores, foundry embers, maw cinders
	_motes = CPUParticles3D.new()
	_motes.amount = 180
	_motes.lifetime = 5.0
	_motes.preprocess = 5.0
	_motes.local_coords = false
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(18, 7, 18)
	_motes.direction = Vector3.UP
	_motes.spread = 180.0
	_motes.initial_velocity_max = 0.25
	var mq := QuadMesh.new()
	mq.size = Vector2(0.11, 0.11)
	mq.material = Gore.additive_mat(Gore.soft, Color.WHITE)
	_motes.mesh = mq
	_motes.scale_amount_min = 0.4
	_motes.scale_amount_max = 1.3
	var mr := Gradient.new()
	mr.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	mr.colors = PackedColorArray([Color.BLACK, Color.WHITE, Color.WHITE, Color.BLACK])
	_motes.color_ramp = mr
	add_child(_motes)


## Walks the finished level and hangs extra wall sconces wherever a floor is far from any light,
## plus soft fill lights over open floors with no wall nearby. Keeps every space readable.
func _auto_lights() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var lights: Array[Vector3] = []
	for n: OmniLight3D in find_children("*", "OmniLight3D", true, false):
		lights.append(n.global_position)
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = Game.L_WORLD
	var pt := PhysicsPointQueryParameters3D.new()
	pt.collision_mask = Game.L_WORLD
	var dirs := [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]
	# 1. every walkable floor cell (10 m grid, 3 m layers) with headroom
	var cands: Array = []  # [light pos, is_sconce]
	var seen := {}
	var y := -14.0
	while y < 124.0:
		for xi in range(-60, 132, 7):
			for zi in range(-196, 112, 7):
				ray.from = Vector3(xi, y + 3.0, zi)
				ray.to = Vector3(xi, y, zi)
				var hit := space.intersect_ray(ray)
				if hit.is_empty() or hit["normal"].y < 0.75:
					continue
				var f: Vector3 = hit["position"]
				var key := Vector3i(roundi(f.x / 9.0), roundi(f.y / 3.0), roundi(f.z / 9.0))
				if seen.has(key) or f.y < kill_height(f) + 1.0:
					continue
				seen[key] = true
				var th := toxic_height(f)
				if f.y < th:
					# under the fen's sludge: a low green glow hanging over the surface
					cands.append([Vector3(f.x, th + 3.2, f.z), "water"])
					continue
				var c := f + Vector3.UP * 2.7
				pt.position = c
				if not space.intersect_point(pt, 1).is_empty():
					continue
				pt.position = f + Vector3.UP * 0.6
				if not space.intersect_point(pt, 1).is_empty():
					continue
				var best := {}
				var best_d := 1e9
				for d: Vector3 in dirs:
					ray.from = c
					ray.to = c + d * 7.0
					var w := space.intersect_ray(ray)
					if not w.is_empty() and absf(w["normal"].y) < 0.3:
						var dd: float = c.distance_to(w["position"])
						if dd < best_d:
							best_d = dd
							best = w
				if best.is_empty():
					cands.append([f + Vector3.UP * 4.5, "fill"])
				else:
					cands.append([best["position"] + best["normal"] * 0.32, "sconce"])
		y += 3.0
	# 2. greedy farthest-first: always light the darkest remaining spot
	var near := PackedFloat32Array()
	near.resize(cands.size())
	for i in cands.size():
		var m := 1e9
		for l in lights:
			m = minf(m, l.distance_squared_to(cands[i][0]))
		near[i] = m
	var cap := 36 if Game.mobile else 130
	for n in cap:
		var bi := -1
		var bd := 9.0 * 9.0
		for i in cands.size():
			if near[i] > bd:
				bd = near[i]
				bi = i
		if bi < 0:
			break
		var at: Vector3 = cands[bi][0]
		match cands[bi][1]:
			"sconce":
				torch(at, Color(1.0, 0.58, 0.26), 2.0, 9.0)
			"water":
				glow(at, Color(0.55, 0.95, 0.4), 1.1, 12.0)
			_:
				glow(at, Color(0.95, 0.72, 0.52), 0.85, 13.0)
		for i in cands.size():
			near[i] = minf(near[i], at.distance_squared_to(cands[i][0]))
	if "--shots" in OS.get_cmdline_user_args() or "--probe" in OS.get_cmdline_user_args():
		print("[lights] floor cells=%d, extra lights placed (cap %d)" % [cands.size(), cap])


func _spawn_player() -> void:
	var p := Player.new()
	p.position = START
	add_child(p)
	p.weapons.give("chewer")
	p.weapons.add_ammo("bullets", 70)


# =====================================================================  building blocks
## Axis-aligned solid from min/max corners.
func blk(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, m: Material, collide := true) -> Node3D:
	return box(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0)), m, collide)


func box(center: Vector3, size: Vector3, m: Material, collide := true, basis := Basis.IDENTITY, parent: Node = null) -> Node3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	var host: Node = parent if parent else self
	if not collide:
		mi.transform = Transform3D(basis, center)
		host.add_child(mi)
		return mi
	var sb := StaticBody3D.new()
	sb.collision_layer = Game.L_WORLD
	sb.collision_mask = 0
	sb.transform = Transform3D(basis, center)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	sb.add_child(mi)
	host.add_child(sb)
	return sb


## A sloped slab whose top surface runs along the line a -> b.
func slab(a: Vector3, b: Vector3, width: float, thick: float, m: Material, parent: Node = null) -> Node3D:
	var z := (b - a).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x)
	var center := (a + b) * 0.5 - y * thick * 0.5
	return box(center, Vector3(width, thick, a.distance_to(b)), m, true, Basis(x, y, z), parent)


func cyl(base: Vector3, r: float, h: float, m: Material, collide := true, r_top := -1.0) -> Node3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = r
	cm.top_radius = r if r_top < 0.0 else r_top
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = m
	if not collide:
		mi.position = base + Vector3.UP * h * 0.5
		add_child(mi)
		return mi
	var sb := StaticBody3D.new()
	sb.collision_layer = Game.L_WORLD
	sb.position = base + Vector3.UP * h * 0.5
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = maxf(r, cm.top_radius)
	sh.height = h
	cs.shape = sh
	sb.add_child(cs)
	sb.add_child(mi)
	add_child(sb)
	return sb


func torch(pos: Vector3, color := Color(1.0, 0.5, 0.18), energy := 2.2, rng := 9.0, bracket := true) -> void:
	var t := Props.Torch.new()
	t.color = color
	t.energy = energy * 2.6
	t.light_range = rng * 1.7
	t.position = pos
	add_child(t)
	if bracket:
		box(pos + Vector3(0, -0.25, 0), Vector3(0.18, 0.5, 0.18), M["iron"], false)


func brazier(pos: Vector3, color := Color(1.0, 0.45, 0.12)) -> void:
	cyl(pos, 0.55, 1.1, M["iron"], true, 0.75)
	torch(pos + Vector3.UP * 1.2, color, 3.2, 13.0, false)


func glow(pos: Vector3, color: Color, energy := 2.0, rng := 10.0, shadows := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy * 1.9
	l.omni_range = rng * 1.35
	l.omni_attenuation = 1.1
	l.shadow_enabled = shadows
	l.light_volumetric_fog_energy = 0.25 if rng > 20.0 else 0.8
	l.position = pos
	add_child(l)
	return l


func item(kind: String, it: String, pos: Vector3, amt := 0, resp := 0.0) -> Pickup:
	var p := Pickup.make(kind, it, amt, resp)
	p.position = pos
	add_child(p)
	return p


func pad(pos: Vector3, target: Vector3, apex: float) -> Props.JumpPad:
	var j := Props.JumpPad.new()
	j.target = target
	j.apex = apex
	j.position = pos
	add_child(j)
	return j


func trig(center: Vector3, size: Vector3, cb: Callable, once := true) -> Props.Trigger:
	var t := Props.Trigger.new()
	t.position = center
	t.once = once
	add_child(t)
	t.setup(size, cb)
	return t


func checkpoint(center: Vector3, size: Vector3, spawn: Vector3, yaw: float) -> void:
	trig(center, size, func():
		Game.player.set_checkpoint(Transform3D(Basis(Vector3.UP, yaw), spawn))
		Game.message("— the bones remember you here —", Color(0.6, 0.55, 0.5), 2.0))


func hazard(kind: String, center: Vector3, size: Vector3, surface: float, dps: float) -> void:
	var h := Props.Hazard.new()
	h.kind = kind
	h.dps = dps
	h.surface_y = surface
	h.position = center
	add_child(h)
	h.setup(size)


func liquid(x0: float, x1: float, z0: float, z1: float, y: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(x1 - x0, z1 - z0)
	mi.mesh = pm
	mi.material_override = m
	mi.position = Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func climb(center: Vector3, size: Vector3, visual := "chain") -> void:
	var c := Props.ClimbZone.new()
	c.position = center
	add_child(c)
	c.setup(size)
	var n := int(maxf(size.x, size.z) / 0.5)
	for i in n:
		var off := Vector3(randf_range(-size.x, size.x) * 0.4, 0, randf_range(-size.z, size.z) * 0.4)
		var w := 0.07 if visual == "chain" else 0.14
		box(center + off, Vector3(w, size.y, w), M["chain"] if visual == "chain" else Game.flat_mat(Color(0.12, 0.16, 0.06), 0.0, 0.9), false)


func barrier(center: Vector3, size: Vector3, open: bool) -> Props.Barrier:
	var b := Props.Barrier.new()
	b.position = center
	b.closed_y = center.y
	b.open_y = center.y - size.y - 0.4
	add_child(b)
	b.setup(size, M["iron"])
	b.set_open(open, true)
	return b


func skull_prop(pos: Vector3, s := 2.6, yaw := -1000.0) -> Node3D:
	var sk: Node3D = Game.scene("res://assets/bm/skulls/skull_0%d.glb" % randi_range(1, 8)).instantiate()
	sk.position = pos
	sk.scale = Vector3.ONE * s
	sk.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU if yaw < -999.0 else yaw, randf_range(-0.3, 0.3))
	add_child(sk)
	return sk


func skull_pile(center: Vector3, radius: float, n: int) -> void:
	for i in n:
		var a := randf() * TAU
		var r := sqrt(randf()) * radius
		var h := (1.0 - r / radius) * radius * 0.5
		skull_prop(center + Vector3(cos(a) * r, h * randf(), sin(a) * r), randf_range(2.2, 3.2))


func carcass(top: Vector3, length: float) -> void:
	box(top + Vector3.DOWN * length * 0.5, Vector3(0.06, length, 0.06), M["chain"], false)
	var mi := MeshInstance3D.new()
	mi.mesh = Gore.meat_meshes.pick_random()
	mi.material_override = Gore.flesh_mat
	mi.scale = Vector3(randf_range(3.0, 4.0), randf_range(7.0, 9.5), randf_range(3.0, 4.0))
	mi.position = top + Vector3.DOWN * (length + 0.7)
	mi.rotation.y = randf() * TAU
	add_child(mi)


func blood(center: Vector3, radius: float, n: int, size := 2.0) -> void:
	for i in n:
		var a := randf() * TAU
		var r := sqrt(randf()) * radius
		Gore.decal(center + Vector3(cos(a) * r, 0.0, sin(a) * r), Vector3.UP, randf_range(size * 0.5, size * 1.5))


func blood_wall(pos: Vector3, normal: Vector3, n: int, spread := 3.0) -> void:
	for i in n:
		var side := normal.cross(Vector3.UP).normalized()
		Gore.decal(pos + side * randf_range(-spread, spread) + Vector3.UP * randf_range(-1.0, 1.5), normal, randf_range(1.0, 2.6))


func ambient(sound: String, pos: Vector3, vol := -6.0, max_d := 40.0) -> void:
	var s: AudioStream = Game.stream(sound)
	if s == null:
		return
	if s is AudioStreamMP3:
		s = s.duplicate()
		(s as AudioStreamMP3).loop = true
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = vol
	p.max_distance = max_d
	p.unit_size = 10.0
	p.autoplay = true
	p.position = pos
	add_child(p)


func underside(center: Vector3, w: float, depth: float, m: Material) -> void:
	## Jagged rock hanging below a floating platform.
	cyl(center + Vector3.DOWN * depth, 0.6, depth, m, false, w * 0.55)


# =====================================================================  spawning / encounters
func yaw_to(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(-d.x, -d.z)


func foe(id: String, pos: Vector3, mode := "normal", list: Variant = null, yaw := INF) -> Enemy:
	var e := Enemy.spawn(id, pos, yaw if yaw != INF else randf() * TAU, mode)
	if list != null:
		(list as Array).append(e)
	return e


func skull(pos: Vector3, list: Variant = null, wake := false) -> FlyingSkull:
	var s := FlyingSkull.spawn(pos)
	if wake:
		s.wake()
	if list != null:
		(list as Array).append(s)
	return s


func later(sec: float, cb: Callable) -> void:
	get_tree().create_timer(sec).timeout.connect(cb)


# =====================================================================  hordes
const HORDE_CAP := 28
var _horde_queue := 0
var _horde_t := 0.0
var _horde_rate := 0.3
var _horde: Array = []


## Queue `count` zombies that claw up out of the floor around the player, a few at a time.
func horde(count: int, rate := 0.3) -> void:
	if "--playtest" in OS.get_cmdline_user_args() or Game.mode == "horde":
		return
	_horde_queue += count
	_horde_rate = rate
	Game.callout("THE HORDE RISES", Color(0.95, 0.25, 0.08))


func horde_alive() -> int:
	_horde = _horde.filter(func(e): return is_instance_valid(e) and not e.is_dead())
	return _horde.size()


func _horde_tick(delta: float) -> void:
	if _horde_queue <= 0:
		return
	_horde_t -= delta
	if _horde_t > 0.0 or horde_alive() >= HORDE_CAP:
		return
	_horde_t = _horde_rate * randf_range(0.6, 1.4)
	var spot: Variant = horde_spot()
	if spot == null:
		return
	_horde_queue -= 1
	_horde.append(foe("shambler" if randf() < 0.85 else "walker", spot, "rise"))


## A floor spot 10-24 m from the player, at roughly their height, open to the sky above and in reach.
func horde_spot(min_r := 10.0, max_r := 24.0) -> Variant:
	var p := Game.player
	if p == null or p.dead:
		return null
	var base := p.global_position
	for attempt in 14:
		var a := randf() * TAU
		var r := randf_range(min_r, max_r)
		var c := base + Vector3(cos(a) * r, 0.0, sin(a) * r)
		var down := Game.world_ray(c + Vector3.UP * 4.0, c + Vector3.DOWN * 6.0)
		if down.is_empty() or down.normal.y < 0.75:
			continue
		var at: Vector3 = down.position
		if absf(at.y - base.y) > 3.5 or at.y < kill_height(at) + 1.0 or at.y < toxic_height(at) + 0.2:
			continue
		if not Game.world_ray(at + Vector3.UP * 0.3, at + Vector3.UP * 2.3).is_empty():
			continue
		if not Game.world_ray(base + Vector3.UP * 1.0, at + Vector3.UP * 1.0).is_empty():
			continue
		return at + Vector3.UP * 0.05
	return null


func _setup_horde_mode() -> void:
	var p := Game.player
	p.global_position = Vector3(0, 0.1, 62)
	p.rotation.y = 0.0
	p.set_checkpoint(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 62)))
	p.weapons.give("scatter")
	p.weapons.add_ammo("shells", 30)
	p.weapons.add_ammo("bullets", 150)
	_gate_in.set_open(false, true)
	_gate_out.set_open(false, true)
	var h := HordeMode.new()
	add_child(h)


func encounter(list: Array, on_clear: Callable, min_time := 5.0) -> void:
	_encounters.append({"list": list, "cb": on_clear, "t": 0.0, "min": min_time, "last": -1})


func _alive(list: Array) -> int:
	var n := 0
	for e in list:
		if is_instance_valid(e) and not e.is_dead():
			n += 1
	return n


func _process(delta: float) -> void:
	_t += delta
	_horde_tick(delta)
	for m in _scroll_mats:
		m.uv1_offset = Vector3(_t * 0.015, _t * 0.006, _t * 0.011)
	for r in _rollers:
		r.rotation.x += delta * 4.0 * (1.0 if r.get_meta("dir", 1) > 0 else -1.0)
	if _bell:
		_bell_swing = move_toward(_bell_swing, 0.0, delta * 0.05)
		_bell.rotation.z = sin(_t * 1.6) * _bell_swing
	var p := Game.player
	if p:
		_ash.global_position = p.global_position + Vector3.UP * 4.0
		_motes.global_position = p.global_position + Vector3.UP * 2.0
		if Game.zone != _mote_zone and MOTES.has(Game.zone):
			_mote_zone = Game.zone
			var mz: Array = MOTES[_mote_zone]
			var mc: Color = mz[0]
			_motes.color = Color(mc.r * mz[3], mc.g * mz[3], mc.b * mz[3])
			_motes.gravity = mz[1]
			_motes.scale_amount_max = 1.3 * mz[2]
		sun.visible = p.global_position.z < -94.0 or p.global_position.x > 40.0
	_enc_tick -= delta
	if _enc_tick > 0.0:
		return
	_enc_tick = 0.5
	for enc in _encounters.duplicate():
		enc["t"] += 0.5
		if enc["t"] < enc["min"]:
			continue
		var n := _alive(enc["list"])
		if n != enc["last"] and n > 0 and n <= 3:
			Game.hud.hint("%d LEFT ALIVE" % n if n > 1 else "ONE LEFT — FIND IT", 3.0)
		enc["last"] = n
		if n == 0 or (n <= 2 and enc["t"] > 150.0):
			_encounters.erase(enc)
			enc["cb"].call()


# =====================================================================  A — THE CHARNEL GATE
func _build_gate() -> void:
	# --- entry corridor (lined with skulls) ---
	blk(-3, 3, -1, 0, 78, 100, M["floor"])
	blk(-4, 4, 6, 7, 78, 101, M["roof"])
	blk(-4, -3, 0, 6, 79, 100, M["skulls"])
	blk(3, 4, 0, 6, 79, 100, M["skulls"])
	blk(-4, 4, -1, 7, 100, 101, M["wall"])
	for z in [97.0, 91.0, 85.0]:
		torch(Vector3(-2.75, 2.8, z), Color(1.0, 0.45, 0.15), 1.8, 8.0)
		torch(Vector3(2.75, 2.8, z - 3.0), Color(1.0, 0.45, 0.15), 1.8, 8.0)
	for z in range(81, 99, 3):
		skull_prop(Vector3(-2.75, 1.0, z + randf()), 2.4, PI * 0.5)
		skull_prop(Vector3(2.75, 1.0, z + randf()), 2.4, -PI * 0.5)
	blood(Vector3(0, 0, 88), 2.5, 6, 1.6)
	blood_wall(Vector3(-3, 2, 84), Vector3.RIGHT, 3, 2.0)
	door(Vector3(0, 0, 100), Vector3.FORWARD, 2.7)
	foe("walker", Vector3(1.6, 0.1, 86), "corpse")
	foe("walker", Vector3(-1.5, 0.1, 81), "corpse")

	# --- the ossuary hall ---
	blk(-18, 18, -1, 0, 39, 78, M["floor"])
	blk(-6, 6, -0.98, 0.01, 52, 64, M["blood_floor"])
	blk(-19, 19, 14, 15, 39, 79, M["roof"])
	blk(-19, -18, 0, 14, 39, 79, M["niches"])
	blk(18, 19, 0, 14, 39, 79, M["niches"])
	blk(-19, -3, 0, 14, 78, 79, M["wall"])
	blk(3, 19, 0, 14, 78, 79, M["wall"])
	blk(-3, 3, 6, 14, 78, 79, M["wall"])
	blk(-19, -3, -1, 14, 39, 40, M["wall"])
	blk(3, 19, -1, 14, 39, 40, M["wall"])
	blk(-3, 3, 6, 14, 39, 40, M["wall"])
	# balconies
	blk(-18, -13, 4.4, 5, 41, 77, M["floor3"])
	blk(13, 18, 4.4, 5, 41, 77, M["floor3"])
	blk(-13.2, -13, 5, 6, 41, 64, M["iron"])
	blk(13, 13.2, 5, 6, 57, 77, M["iron"])
	for z in [44.0, 52.0, 60.0, 68.0, 76.0]:
		cyl(Vector3(-13.4, 0, z), 0.35, 4.4, M["bone"])
		cyl(Vector3(13.4, 0, z), 0.35, 4.4, M["bone"])
	# pillars
	for z in [48.0, 59.0, 70.0]:
		for x in [-8.0, 8.0]:
			cyl(Vector3(x, 0, z), 1.15, 14.0, M["wall3"])
			torch(Vector3(x - signf(x) * 1.35, 3.4, z), Color(1.0, 0.42, 0.12), 2.0, 9.0)
	# altar + the first real gun
	blk(-2, 2, 0, 1, 56, 60, M["bones"])
	blk(-2.6, 2.6, 0, 0.35, 55.4, 60.6, M["wall3"])
	item("weapon", "scatter", Vector3(0, 1.0, 58))
	skull_pile(Vector3(-1.6, 1.0, 56.4), 0.4, 3)
	skull_pile(Vector3(1.6, 1.0, 59.6), 0.4, 3)
	# the way up: sarcophagi (west), chains (east)
	blk(-11, -9, 0, 1.6, 64, 68, M["bones"])
	blk(-13, -11, 0, 3.3, 68, 72, M["bones"])
	climb(Vector3(12.4, 3.2, 53), Vector3(1.2, 6.4, 2.2))
	box(Vector3(12.4, 9.6, 53), Vector3(0.1, 8.8, 0.1), M["chain"], false)
	# corners, piles, braziers
	brazier(Vector3(-15, 0, 44))
	brazier(Vector3(15, 0, 44))
	brazier(Vector3(-15, 0, 74))
	brazier(Vector3(15, 0, 74))
	skull_pile(Vector3(-16.5, 0, 50), 1.4, 12)
	skull_pile(Vector3(16.5, 0, 66), 1.4, 12)
	skull_pile(Vector3(-16, 5, 70), 1.2, 8)
	for z in range(42, 77, 4):
		skull_prop(Vector3(-18.3, randf_range(7.0, 12.0), z), 2.6, PI * 0.5)
		skull_prop(Vector3(18.3, randf_range(7.0, 12.0), z), 2.6, -PI * 0.5)
	for x in range(-12, 13, 8):
		carcass(Vector3(x, 14, 64 + randf_range(-3, 3)), randf_range(4.0, 7.0))
	blood(Vector3(0, 0, 58), 10.0, 18, 2.4)
	blood_wall(Vector3(-18, 2, 60), Vector3.RIGHT, 5, 10.0)
	blood_wall(Vector3(18, 2, 56), Vector3.LEFT, 5, 10.0)
	door(Vector3(-11, 0, 78), Vector3.FORWARD, 2.6)
	door(Vector3(11, 0, 78), Vector3.FORWARD, 2.6)
	sigil(Vector3(0, 10, 40), Vector3.BACK, 6.5)
	glow(Vector3(0, 10, 58), Color(0.85, 0.2, 0.08), 2.4, 28.0)
	glow(Vector3(0, 8, 46), Color(0.9, 0.45, 0.2), 1.4, 18.0)
	glow(Vector3(0, 8, 72), Color(0.9, 0.45, 0.2), 1.4, 18.0)
	# loot
	item("health", "vial", Vector3(-6, 0, 74))
	item("health", "vial", Vector3(6, 0, 74))
	item("health", "vial", Vector3(0, 0, 44))
	item("armor", "shard", Vector3(-4, 0, 46))
	item("armor", "shard", Vector3(4, 0, 46))
	item("armor", "shard", Vector3(-10, 1.6, 66))
	item("ammo", "shells", Vector3(10, 0, 70))
	item("ammo", "shells", Vector3(-10, 0, 48))
	item("armor", "ribcage", Vector3(-15.5, 5, 46))
	item("health", "heart", Vector3(15.5, 5, 74))
	item("ammo", "bullets", Vector3(15.5, 5, 44))
	# doors
	_gate_in = barrier(Vector3(0, 3, 78.5), Vector3(6, 6, 0.8), true)
	_gate_out = barrier(Vector3(0, 3, 39.5), Vector3(6, 6, 0.8), false)
	trig(Vector3(0, 1.5, 58), Vector3(7, 3, 7), _gate_ambush)

	# --- tunnel down to the fen ---
	slab(Vector3(0, 0, 40), Vector3(0, -9, 26), 6.0, 1.2, M["floor3"])
	slab(Vector3(0, 7.2, 40), Vector3(0, -1.8, 26), 8.0, 1.2, M["roof"])
	blk(-4, -3, -11, 7, 26, 39, M["rough"])
	blk(3, 4, -11, 7, 26, 39, M["rough"])
	torch(Vector3(-2.7, -1.5, 33), Color(0.6, 1.0, 0.3), 1.6, 8.0)
	torch(Vector3(2.7, -4.5, 29), Color(0.6, 1.0, 0.3), 1.6, 8.0)
	trig(Vector3(0, -3, 33), Vector3(6, 8, 4), _enter_fen)


func _populate_gate() -> void:
	for spot in [Vector3(-6, 0.1, 66), Vector3(5, 0.1, 70), Vector3(-4, 0.1, 50), Vector3(7, 0.1, 52),
			Vector3(-12, 0.1, 58), Vector3(12, 0.1, 62), Vector3(-15.5, 5.1, 60), Vector3(15.5, 5.1, 66)]:
		_hall_sleepers.append(foe("walker", spot, "lying"))


func _gate_ambush() -> void:
	_gate_in.set_open(false)
	Game.player.set_checkpoint(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 64)))
	Game.callout("THE DEAD ARE AWAKE", Color(0.9, 0.08, 0.03))
	Game.snd2d("bigroar", -6.0, 0.7)
	Game.player.add_trauma(0.5)
	var list: Array = []
	for e in _hall_sleepers:
		if is_instance_valid(e) and not e.is_dead():
			list.append(e)
			later(randf_range(0.2, 2.5), e.wake)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		foe("walker", Vector3(cos(a) * 9.0, 0.1, 58 + sin(a) * 9.0), "rise", list)
	later(4.0, horde.bind(18, 0.35))
	later(6.0, func():
		foe("walker", Vector3(-15.5, 5.1, 52), "drop", list)
		foe("walker", Vector3(15.5, 5.1, 50), "drop", list)
		skull(Vector3(-10, 10, 76), list, true)
		skull(Vector3(10, 10, 76), list, true))
	later(12.0, func():
		Game.snd2d("groan", -2.0, 0.6)
		for i in 3:
			foe("walker", Vector3(randf_range(-10, 10), 0.1, randf_range(44, 52)), "rise", list)
		foe("spider", Vector3(0, 13, 72), "drop", list))
	encounter(list, func():
		_gate_out.set_open(true)
		Game.callout("THE BONE GATE GRINDS OPEN", Color(0.9, 0.75, 0.5))
		Game.snd2d("gate_open", 0.0)
		Game.player.set_checkpoint(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 44))), 14.0)


# =====================================================================  B — THE ROT FEN
func _build_fen() -> void:
	blk(-40, 40, -14, -12.2, -30, 26, M["mud"])
	blk(-41, -40, -14, 14, -31, 27, M["seep"])
	blk(40, 41, -14, 14, -31, 27, M["seep"])
	blk(-41, 41, -14, 14, -31, -30, M["seep"])
	blk(-41, -3, -14, 14, 26, 27, M["seep"])
	blk(3, 41, -14, 14, 26, 27, M["seep"])
	blk(-3, 3, -2.5, 14, 26, 27, M["seep"])
	# ceiling with the Gullet opening (x -8..8, z -28..-16)
	blk(-40, -8, 12, 14, -30, 26, M["rough"])
	blk(8, 40, 12, 14, -30, 26, M["rough"])
	blk(-8, 8, 12, 14, -16, 26, M["rough"])
	blk(-8, 8, 12, 14, -30, -28, M["rough"])
	# the Gullet shaft up to the foundry
	blk(-9, -8, 12, 38, -29, -15, M["burnt"])
	blk(8, 9, 12, 38, -29, -15, M["burnt"])
	blk(-9, 9, 12, 38, -29, -28, M["burnt"])
	blk(-9, 9, 12, 38, -16, -15, M["burnt"])
	for y in [16.0, 24.0, 32.0]:
		glow(Vector3(0, y, -22), Color(1.0, 0.25, 0.05), 5.0, 16.0)
		blk(-7.95, -7.8, y - 0.2, y + 0.2, -27.5, -16.5, M["red_glow"], false)
		blk(7.8, 7.95, y - 0.2, y + 0.2, -27.5, -16.5, M["red_glow"], false)
	# entry ledge
	blk(-6, 6, -14, -9, 18, 26, M["rough"])
	# the toxic water
	liquid(-40, 40, -30, 26, -11.0, M["toxic"])
	hazard("toxic", Vector3(0, -11.6, -2), Vector3(80, 1.3, 56), -11.0, 5.0)
	# islands
	blk(-16, -8, -13, -10, 6, 14, M["moss"])
	blk(6, 13, -13, -9.5, 3, 12, M["moss"])
	blk(-29, -19, -13, -10, -6, 2, M["moss"])
	blk(17, 26, -13, -9, -11, -2, M["moss"])
	blk(-9, -3, -13, -10.5, -7, -1, M["rubble"])
	blk(-5, 5, -13, -10, -25, -17, M["rubble"])
	blk(-30, -24, -13, -9.5, -26, -20, M["moss"])
	# the climb to the mortar rock
	blk(18, 20.5, -13, -10, 15, 17.5, M["rubble"])
	blk(21, 23.5, -13, -8, 17, 19.5, M["rubble"])
	blk(24, 26.5, -13, -6, 19, 21.5, M["rubble"])
	blk(27, 29.5, -13, -4, 19.5, 22, M["rubble"])
	blk(29.5, 37, -13, -2, 11, 21, M["rough"])
	item("weapon", "mortar", Vector3(33, -2, 16))
	item("ammo", "bombs", Vector3(35.5, -2, 13))
	item("ammo", "bombs", Vector3(31, -2, 12.5))
	torch(Vector3(30.5, -0.8, 19.5), Color(0.55, 1.0, 0.25), 2.4, 10.0)
	skull_pile(Vector3(35, -2, 19), 1.0, 7)
	# secret: the Black Heart on the west outcrop (climb the roots)
	blk(-40, -35, -13, 2, -12, -6, M["rough"])
	climb(Vector3(-34.6, -5.0, -9), Vector3(1.2, 14.4, 2.4), "roots")
	item("health", "blackheart", Vector3(-37.5, 2, -10.5))
	item("armor", "ribcage", Vector3(-37.5, 2, -7.5))
	torch(Vector3(-39.3, 3.5, -9), Color(0.9, 0.05, 0.02), 2.0, 7.0)
	# dead trees + stalactites
	var dead := Game.flat_mat(Color(0.09, 0.08, 0.06), 0.0, 0.95)
	for spot in [Vector2(-12, 10), Vector2(9, 6), Vector2(-24, -4), Vector2(-27, -23), Vector2(30, -18), Vector2(-33, 14), Vector2(14, -20)]:
		var base := Vector3(spot.x, -12.2, spot.y)
		cyl(base, 0.55, 9.0, dead, true, 0.2)
		for k in 3:
			var a := randf() * TAU
			var limb := Vector3(cos(a), randf_range(0.3, 0.9), sin(a)).normalized()
			box(base + Vector3.UP * randf_range(4.0, 8.0) + limb * 1.4, Vector3(0.18, 0.18, 3.0), dead, false, Basis.looking_at(limb))
	for i in 26:
		var p := Vector3(randf_range(-38, 38), 12, randf_range(-28, 24))
		if absf(p.x) < 9.0 and p.z < -14.0:
			continue
		var h := randf_range(3.0, 9.0)
		cyl(p + Vector3.DOWN * h, 0.05, h, M["rough"], false, randf_range(0.6, 1.4))
	# lights
	for spot in [Vector3(-12, -9, 10), Vector3(9, -8.5, 7), Vector3(-24, -9, -2), Vector3(21, -8, -6), Vector3(0, -9, -21), Vector3(-6, -9.5, -4)]:
		torch(spot, Color(0.55, 1.0, 0.25), 2.2, 11.0, false)
		cyl(spot + Vector3.DOWN * 1.0, 0.12, 0.9, M["bone"], false)
	glow(Vector3(0, 4, 0), Color(0.3, 0.6, 0.1), 1.2, 40.0)
	glow(Vector3(0, -6, -22), Color(1.0, 0.3, 0.05), 2.5, 14.0)
	ambient("cave_drips", Vector3(0, 0, 0), -2.0, 60.0)
	ambient("cave_deep", Vector3(-20, -5, -10), -6.0, 50.0)
	# the Gullet launch pad
	pad(Vector3(0, -10, -19), Vector3(0, 40, -34), 46.0)
	box(Vector3(0, -9.98, -19), Vector3(4.5, 0.02, 4.5), Game.flat_mat(Color(0.5, 0.05, 0.0), 2.0), false)
	# loot
	item("ammo", "shells", Vector3(-3, -9, 22))
	item("health", "vial", Vector3(3, -9, 22))
	item("health", "vial", Vector3(0, -9, 20))
	item("ammo", "bullets", Vector3(-12, -10, 12))
	item("health", "heart", Vector3(9, -9.5, 10))
	item("armor", "shard", Vector3(-24, -10, 0))
	item("armor", "shard", Vector3(-26, -10, -3))
	item("ammo", "shells", Vector3(21, -9, -9))
	item("armor", "shard", Vector3(-27, -9.5, -23))
	item("health", "heart", Vector3(-27, -9.5, -21))
	item("ammo", "shells", Vector3(-3, -10, -23))
	item("ammo", "bullets", Vector3(3, -10, -23))
	item("health", "vial", Vector3(-6, -10.5, -4))
	blood(Vector3(0, -9, 22), 3.0, 5, 2.0)
	checkpoint(Vector3(0, -7.5, 21), Vector3(12, 3, 6), Vector3(0, -8.9, 21), 0.0)
	trig(Vector3(0, -10, 2), Vector3(70, 6, 8), _fen_risers)


func _enter_fen() -> void:
	Game.set_zone("fen")
	foe("bloater", Vector3(-24, -9.9, -2), "normal")
	foe("bloater", Vector3(21, -8.9, -6), "normal")
	foe("walker", Vector3(-12, -9.9, 10), "normal")
	foe("walker", Vector3(9, -9.4, 7), "normal")
	foe("walker", Vector3(-6, -10.4, -4), "normal")
	foe("walker", Vector3(-14, -9.9, 12), "lying")
	foe("walker", Vector3(10, -9.4, 10), "lying")
	foe("walker", Vector3(23, -8.9, -9), "lying")
	foe("spider", Vector3(-30, -12, 15), "normal")
	foe("spider", Vector3(30, -12, -20), "normal")
	foe("spider", Vector3(-20, -12, -22), "normal")
	foe("ogre", Vector3(3, -9.9, -21), "normal", null, 0.0)
	skull(Vector3(28, 3, 12))
	skull(Vector3(32, 4, 8))
	skull(Vector3(26, 2, 4))


func _fen_risers() -> void:
	Game.callout("THE DROWNED RISE", Color(0.5, 0.9, 0.2))
	Game.snd2d("squelch", 0.0, 0.7)
	for spot in [Vector3(-8, -12.1, 0), Vector3(8, -12.1, -2), Vector3(-4, -12.1, 12), Vector3(14, -12.1, 14),
			Vector3(-18, -12.1, 4), Vector3(4, -12.1, -10), Vector3(-14, -12.1, -12)]:
		foe("walker", spot, "rise")
	horde(26, 0.28)


# =====================================================================  C — THE RENDERING FOUNDRY
func _build_foundry() -> void:
	# floor, broken by two lava channels and the grinder pit
	blk(-36, -8, 38, 40, -46, -15, M["brick"])
	blk(8, 36, 38, 40, -46, -15, M["brick"])
	blk(-8, 8, 38, 40, -46, -28, M["brick"])
	blk(-36, 36, 35, 38, -50, -46, M["basalt"])
	blk(-36, -6, 38, 40, -66, -50, M["brick"])
	blk(6, 36, 38, 40, -66, -50, M["brick"])
	blk(-6, 6, 38, 40, -54, -50, M["brick"])
	blk(-6, 6, 38, 40, -66, -62, M["brick"])
	blk(-6, 6, 34, 37, -62, -54, M["soot"])
	blk(-36, 36, 35, 38, -70, -66, M["basalt"])
	blk(-36, 36, 38, 40, -92, -70, M["brick"])
	# lava
	liquid(-36, 36, -50, -46, 38.6, M["lava"])
	liquid(-36, 36, -70, -66, 38.6, M["lava"])
	hazard("lava", Vector3(0, 38.4, -48), Vector3(72, 1.2, 4), 38.7, 30.0)
	hazard("lava", Vector3(0, 38.4, -68), Vector3(72, 1.2, 4), 38.7, 30.0)
	for x in range(-32, 33, 9):
		glow(Vector3(x, 41.2, -48), Color(1.0, 0.35, 0.05), 3.2, 11.0)
		glow(Vector3(x + 4, 41.2, -68), Color(1.0, 0.35, 0.05), 3.2, 11.0)
	# bridges
	blk(-1.5, 1.5, 39.4, 40, -50, -46, M["rust"])
	blk(18.5, 21.5, 39.4, 40, -50, -46, M["rust"])
	blk(-21.5, -18.5, 39.4, 40, -70, -66, M["rust"])
	blk(18.5, 21.5, 39.4, 40, -70, -66, M["rust"])
	# the grinder
	liquid(-6, 6, -62, -54, 37.4, M["blood_pool"])
	hazard("blood", Vector3(0, 37.8, -58), Vector3(12, 1.8, 8), 38.6, 60.0)
	var spike := Game.flat_mat(Color(0.35, 0.3, 0.28), 0.0, 0.35)
	for i in 2:
		var roller := Node3D.new()
		roller.position = Vector3(0, 37.6, -56.3 - i * 3.4)
		roller.set_meta("dir", 1 if i == 0 else -1)
		add_child(roller)
		var core := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.9
		cm.bottom_radius = 0.9
		cm.height = 11.6
		core.mesh = cm
		core.material_override = M["rust"]
		core.rotation.z = PI * 0.5
		roller.add_child(core)
		for k in 18:
			var s := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = 0.0
			sm.bottom_radius = 0.16
			sm.height = 0.8
			s.mesh = sm
			s.material_override = spike
			var a := TAU * k / 6.0
			s.position = Vector3(-5.0 + (k % 6) * 2.0 + (k / 6) * 0.6, cos(a) * 1.1, sin(a) * 1.1)
			s.rotation.x = a
			roller.add_child(s)
		_rollers.append(roller)
	blood(Vector3(0, 40, -58), 8.0, 12, 2.6)
	glow(Vector3(0, 38.5, -58), Color(0.9, 0.05, 0.02), 3.0, 10.0)
	# walls, ceiling and the chimney
	blk(-37, -36, 35, 66, -93, -15, M["burnt"])
	blk(36, 37, 35, 66, -93, -15, M["burnt"])
	blk(-37, 37, 40, 66, -16, -15, M["burnt"])
	blk(-37, 37, 35, 66, -93, -92, M["burnt"])
	blk(-37, 37, 64, 66, -80, -15, M["soot"])
	blk(-37, -6, 64, 66, -93, -80, M["soot"])
	blk(6, 37, 64, 66, -93, -80, M["soot"])
	blk(-7, -6, 66, 86, -93, -79, M["brick"])
	blk(6, 7, 66, 86, -93, -79, M["brick"])
	blk(-7, 7, 66, 86, -80, -79, M["brick"])
	blk(-7, 7, 66, 86, -93, -92, M["brick"])
	for y in [68.0, 76.0, 84.0]:
		glow(Vector3(0, y, -86), Color(1.0, 0.3, 0.05), 3.0, 10.0)
	# railing around the Gullet so you don't fall back down by accident
	blk(-8, -7.8, 40, 40.9, -28, -16, M["iron"])
	blk(7.8, 8, 40, 40.9, -28, -16, M["iron"])
	glow(Vector3(0, 41, -22), Color(1.0, 0.25, 0.05), 2.0, 10.0)
	# catwalks + cross bridge + gallery
	blk(-36, -30, 47.5, 48, -88, -36, M["rust"])
	blk(30, 36, 47.5, 48, -88, -36, M["rust"])
	slab(Vector3(-33, 40, -20), Vector3(-33, 48, -36), 6.0, 0.5, M["rust"])
	pad(Vector3(26, 40, -24), Vector3(33, 48, -42), 51.5)
	blk(-30, 30, 47.5, 48, -59.5, -56.5, M["rust"])
	blk(-20, 20, 55.5, 56, -92, -78, M["rust"])
	slab(Vector3(-30, 48, -86), Vector3(-20, 56, -86), 4.0, 0.5, M["rust"])
	slab(Vector3(30, 48, -86), Vector3(20, 56, -86), 4.0, 0.5, M["rust"])
	for x in [-19.0, 19.0, -6.0, 6.0]:
		cyl(Vector3(x, 40, -79), 0.45, 15.5, M["iron"])
	for z in [-40.0, -52.0, -64.0, -76.0, -86.0]:
		cyl(Vector3(-30.5, 40, z), 0.3, 7.5, M["iron"])
		cyl(Vector3(30.5, 40, z), 0.3, 7.5, M["iron"])
	# rendering vats
	for x in [-20.0, 20.0]:
		cyl(Vector3(x, 40, -30), 3.0, 6.0, M["rust"])
		cyl(Vector3(x, 46, -30), 2.7, 0.1, M["blood_pool"], false)
		glow(Vector3(x, 47.5, -30), Color(0.9, 0.08, 0.02), 2.0, 8.0)
	# furnaces on the south wall
	for x in [-29.0, 29.0]:
		blk(x - 5, x + 5, 40, 49, -92, -88.5, M["brick"])
		blk(x - 3.0, x + 3.0, 40, 45, -88.6, -88.4, M["lava"], false)
		torch(Vector3(x, 40.6, -88.0), Color(1.0, 0.45, 0.1), 3.0, 10.0, false)
		glow(Vector3(x, 42, -86), Color(1.0, 0.4, 0.08), 4.0, 14.0, true)
		ambient("fire_medium", Vector3(x, 42, -88), -4.0, 30.0)
	# carcasses on hooks
	for x in range(-24, 25, 8):
		carcass(Vector3(x, 64, -38 + randf_range(-1, 1)), randf_range(8.0, 12.0))
		carcass(Vector3(x + 4, 64, -76 + randf_range(-1, 1)), randf_range(5.0, 7.0))
	for z in range(-24, -90, -12):
		torch(Vector3(-35.6, 44, z), Color(1.0, 0.45, 0.12), 2.2, 10.0)
		torch(Vector3(35.6, 44, z - 6), Color(1.0, 0.45, 0.12), 2.2, 10.0)
	for gz in [-28.0, -55.0, -82.0]:
		for gx in [-20.0, 0.0, 20.0]:
			glow(Vector3(gx, 58, gz), Color(0.9, 0.38, 0.15), 1.6, 26.0)
	blood_wall(Vector3(-36, 42, -40), Vector3.RIGHT, 4, 8.0)
	blood_wall(Vector3(36, 42, -60), Vector3.LEFT, 4, 8.0)
	# loot
	item("ammo", "bullets", Vector3(-3, 40, -38))
	item("ammo", "shells", Vector3(3, 40, -38))
	item("health", "vial", Vector3(-12, 40, -20))
	item("health", "vial", Vector3(12, 40, -20))
	item("weapon", "impaler", Vector3(-33, 48, -64))
	item("ammo", "stakes", Vector3(-33, 48, -74))
	item("ammo", "stakes", Vector3(33, 48, -70))
	item("armor", "shard", Vector3(33, 48, -46))
	item("armor", "shard", Vector3(-33, 48, -46))
	item("ammo", "bombs", Vector3(15, 48, -58))
	item("health", "heart", Vector3(-15, 48, -58))
	item("ammo", "shells", Vector3(-20, 40, -80))
	item("ammo", "bullets", Vector3(20, 40, -80))
	item("health", "vial", Vector3(-10, 40, -86))
	item("frenzy", "", Vector3(-15, 56, -89))
	item("health", "heart", Vector3(15, 56, -89))
	item("armor", "ribcage", Vector3(0, 56, -90))
	item("ammo", "bombs", Vector3(9, 56, -85))
	trig(Vector3(0, 41.5, -36), Vector3(16, 4, 14), _enter_foundry)


func _enter_foundry() -> void:
	Game.set_zone("foundry")
	Game.player.set_checkpoint(Transform3D(Basis.IDENTITY, Vector3(0, 40.1, -36)))
	var list: Array = []
	foe("necro", Vector3(-33, 48.1, -60), "normal", list, PI * -0.5)
	foe("necro", Vector3(33, 48.1, -50), "normal", list, PI * 0.5)
	for spot in [Vector3(-14, 40.1, -40), Vector3(14, 40.1, -42), Vector3(-20, 40.1, -60), Vector3(22, 40.1, -60), Vector3(-8, 40.1, -80), Vector3(10, 40.1, -82)]:
		foe("walker", spot, "corpse")
	for spot in [Vector3(-24, 40.1, -40), Vector3(24, 40.1, -38), Vector3(-12, 40.1, -74), Vector3(12, 40.1, -76)]:
		foe("walker", spot, "lying", list)
	foe("walker", Vector3(-15, 40.1, -55), "normal", list)
	foe("walker", Vector3(16, 40.1, -55), "normal", list)
	foe("bloater_armored", Vector3(-22, 40.1, -80), "normal", list, 0.0)
	later(5.0, horde.bind(28, 0.3))
	for spot in [Vector3(-10, 50, -60), Vector3(10, 50, -62), Vector3(0, 52, -72)]:
		skull(spot, list)
	later(4.0, func():
		Game.snd2d("shriek", -4.0, 1.3)
		for spot in [Vector3(-20, 62, -50), Vector3(20, 62, -56), Vector3(0, 62, -76), Vector3(-10, 62, -40)]:
			foe("spider", spot, "drop", list))
	later(11.0, func():
		Game.callout("SOMETHING BREAKS OUT OF THE FURNACE", Color(1.0, 0.4, 0.05))
		Gore.fire_puff(Vector3(29, 43, -87), 3.0, 30)
		Game.snd("explosion", Vector3(29, 43, -87), 6.0, 0.6)
		foe("ogre", Vector3(29, 40.1, -85), "drop", list, 0.0)
		foe("walker", Vector3(-29, 40.1, -85), "drop", list, 0.0))
	encounter(list, func():
		pad(Vector3(0, 56, -82), Vector3(0, 92, -102), 97.0)
		glow(Vector3(0, 60, -82), Color(1.0, 0.3, 0.05), 5.0, 14.0)
		Game.callout("THE CHIMNEY BREATHES — RIDE THE FIRE", Color(1.0, 0.5, 0.1))
		Game.hud.hint("A launch pad has opened on the high gallery (south end)", 6.0)
		Game.snd2d("fireball", 0.0, 0.5)
		Game.player.set_checkpoint(Transform3D(Basis.IDENTITY, Vector3(0, 56.1, -86))), 15.0)


# =====================================================================  D — THE FROSTBITTEN BELFRY
func _build_belfry() -> void:
	var plank: Material = M["iron"]
	blk(-6, 6, 88, 92, -108, -96, M["snow"])
	underside(Vector3(0, 88, -102), 12.0, 14.0, M["rough"])
	slab(Vector3(0, 92, -108), Vector3(0, 95, -118), 2.5, 0.6, plank)
	blk(-4, 4, 91, 95, -126, -118, M["snow"])
	underside(Vector3(0, 91, -122), 8.0, 10.0, M["rough"])
	blk(-9, -4, 94.4, 95, -123.25, -120.75, plank)
	blk(-14, -12, 94.4, 95, -123.25, -120.75, plank)
	blk(-22, -14, 91, 95, -126, -118, M["snow"])
	underside(Vector3(-18, 91, -122), 8.0, 10.0, M["rough"])
	pad(Vector3(-18, 95, -124), Vector3(-16, 104, -139), 109.0)
	blk(-21, -11, 100, 104, -145, -135, M["snow"])
	underside(Vector3(-16, 100, -140), 10.0, 12.0, M["rough"])
	slab(Vector3(-11, 104, -140), Vector3(6, 107, -140), 2.5, 0.6, plank)
	blk(6, 14, 103, 107, -144, -136, M["snow"])
	underside(Vector3(10, 103, -140), 8.0, 9.0, M["rough"])
	blk(8.5, 11.5, 104.5, 108.5, -149.5, -146.5, M["frost"])
	blk(4.5, 7.5, 106, 110, -154, -151, M["frost"])
	blk(1, 4, 107, 111, -157.5, -154.5, M["frost"])
	blk(-8, 8, 108, 112, -174, -158, M["snow"])
	underside(Vector3(0, 108, -166), 16.0, 18.0, M["rough"])
	# ruined belfry walls
	blk(-8, -7, 112, 118, -174, -164, M["wall3"])
	blk(-8, 0, 112, 115, -174, -173, M["wall3"])
	blk(7, 8, 112, 114, -170, -158, M["wall3"])
	# the great bell
	cyl(Vector3(-5.5, 112, -168), 0.5, 13.0, M["iron"])
	cyl(Vector3(5.5, 112, -168), 0.5, 13.0, M["iron"])
	blk(-6.5, 6.5, 124.5, 125.6, -168.6, -167.4, M["iron"])
	_bell = Node3D.new()
	_bell.position = Vector3(0, 124.5, -168)
	add_child(_bell)
	var bell := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.6
	bm.bottom_radius = 3.4
	bm.height = 5.2
	bm.radial_segments = 24
	bell.mesh = bm
	bell.material_override = M["bronze"]
	bell.position.y = -3.0
	_bell.add_child(bell)
	var lip := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.2
	tm.outer_radius = 3.6
	lip.mesh = tm
	lip.material_override = M["bronze"]
	lip.position.y = -5.5
	_bell.add_child(lip)
	glow(Vector3(0, 116, -168), Color(0.9, 0.3, 0.1), 2.5, 12.0)
	# frozen torches + braziers
	for spot in [Vector3(-5, 92, -97), Vector3(5, 92, -107), Vector3(-17, 104, -136), Vector3(10, 107, -137), Vector3(-7, 112, -159), Vector3(7, 112, -173)]:
		brazier(spot, Color(0.55, 0.65, 1.0))
	skull_pile(Vector3(-6, 112, -172), 1.0, 8)
	skull_pile(Vector3(5, 112, -160), 0.8, 5)
	ambient("wind_calm", Vector3(0, 100, -130), 0.0, 80.0)
	# loot
	item("health", "heart", Vector3(3, 92, -99))
	item("armor", "shard", Vector3(-3, 92, -99))
	item("ammo", "shells", Vector3(0, 95, -123))
	item("health", "vial", Vector3(-18, 95, -120))
	item("weapon", "skullcaster", Vector3(-16, 104, -141))
	item("ammo", "rockets", Vector3(-19, 104, -143))
	item("ammo", "rockets", Vector3(-13, 104, -143))
	item("ammo", "stakes", Vector3(10, 107, -138))
	item("ammo", "bombs", Vector3(12, 107, -142))
	item("weapon", "exsang", Vector3(0, 112, -162))
	item("ammo", "cells", Vector3(-4, 112, -171))
	item("ammo", "cells", Vector3(4, 112, -171))
	item("armor", "plate", Vector3(-6, 112, -160))
	item("health", "heart", Vector3(6, 112, -162))
	# triggers
	trig(Vector3(0, 93.5, -102), Vector3(12, 4, 12), _enter_belfry)
	checkpoint(Vector3(-16, 105.5, -140), Vector3(10, 3, 10), Vector3(-16, 104.1, -138), 0.0)
	trig(Vector3(0, 113.5, -166), Vector3(16, 4, 16), _bell_ambush)
	# the bridge to the Maw (rises when the bell is answered)
	_maw_bridge = Node3D.new()
	add_child(_maw_bridge)
	slab(Vector3(8, 112, -166), Vector3(48, 88, -152), 3.2, 0.9, M["femurs"], _maw_bridge)
	for i in 6:
		var t := (i + 0.5) / 6.0
		var p := Vector3(8, 112, -166).lerp(Vector3(48, 88, -152), t)
		var l := OmniLight3D.new()
		l.light_color = Color(0.9, 0.1, 0.05)
		l.light_energy = 1.5
		l.omni_range = 6.0
		l.position = p + Vector3.UP * 1.5
		_maw_bridge.add_child(l)
	_maw_bridge.position.y = -80.0
	_maw_bridge.visible = false


func _enter_belfry() -> void:
	Game.set_zone("belfry")
	Game.player.set_checkpoint(Transform3D(Basis.IDENTITY, Vector3(0, 92.1, -100)))
	foe("harpy", Vector3(10, 101, -116), "normal")
	foe("harpy", Vector3(-12, 103, -128), "normal")
	foe("demon", Vector3(-16, 104.1, -143), "normal", null, 0.0)
	foe("walker", Vector3(10, 107.1, -141), "normal")
	foe("walker", Vector3(2, 95.1, -124), "normal")
	for spot in [Vector3(4, 98, -116), Vector3(-6, 99, -120), Vector3(-14, 106, -132)]:
		skull(spot)
	later(3.0, horde.bind(14, 0.45))


func _bell_ambush() -> void:
	Game.player.set_checkpoint(Transform3D(Basis.IDENTITY, Vector3(0, 112.1, -160)))
	_bell_swing = 0.25
	Game.snd("bell", _bell.global_position, 10.0, 1.0, 0.0)
	later(1.6, func(): Game.snd("bell", _bell.global_position, 8.0, 0.99, 0.0))
	Game.player.add_trauma(0.4)
	Game.callout("THE BELL TOLLS — SOMETHING BELOW ANSWERS", Color(0.8, 0.75, 0.95))
	later(3.0, func(): Game.snd2d("bigroar", -8.0, 0.45))
	later(4.0, horde.bind(18, 0.35))
	var list: Array = []
	later(2.0, func():
		for a in [0.0, 2.1, 4.2]:
			foe("harpy", Vector3(cos(a) * 18.0, 120, -166 + sin(a) * 18.0), "drop", list)
		for i in 6:
			skull(Vector3(randf_range(-12, 12), randf_range(116, 122), randf_range(-178, -150)), list, true))
	later(5.0, func():
		foe("demon", Vector3(-6, 112.1, -172), "drop", list)
		foe("walker", Vector3(6, 112.1, -172), "drop", list)
		foe("walker", Vector3(-6, 112.1, -160), "drop", list))
	later(10.0, func():
		foe("demon", Vector3(6, 112.1, -170), "drop", list)
		foe("spider", Vector3(0, 112.1, -174), "drop", list))
	encounter(list, _raise_maw_bridge, 12.0)


func _raise_maw_bridge() -> void:
	_maw_bridge.visible = true
	var tw := create_tween()
	tw.tween_property(_maw_bridge, "position:y", 0.0, 4.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	Game.snd2d("rubble", 2.0, 0.6)
	Game.snd2d("gate_open", 0.0, 0.7)
	Game.player.add_trauma(0.4)
	Game.callout("A BRIDGE OF BONE RISES FROM THE DARK", Color(0.9, 0.8, 0.6))
	Game.hud.hint("Follow the bone bridge east, down into the Maw", 6.0)
	_bell_swing = 0.15
	Game.snd("bell", _bell.global_position, 8.0, 0.98, 0.0)


# =====================================================================  E — THE MAW OF FLESHVOW
func _build_maw() -> void:
	var c := MAW_C
	blk(c.x - 36, c.x + 36, 34, 40, c.z - 36, c.z + 36, M["blood_floor"])
	blk(c.x - 8, c.x + 8, 39.98, 40.01, c.z - 8, c.z + 8, M["skulls_b"])
	sigil(Vector3(c.x, 40.01, c.z), Vector3.UP, 13.0)
	# ring wall
	var segs := 20
	for i in segs:
		var a := TAU * i / segs
		var center := Vector3(c.x + cos(a) * 33.5, 63.0, c.z + sin(a) * 33.5)
		box(center, Vector3(3.0, 46.0, 11.2), M["basalt"] if i % 2 == 0 else M["skulls_b"], true, Basis(Vector3.UP, -a))
		if i % 2 == 1:
			# blood falls running down the walls
			var inner := Vector3(c.x + cos(a) * 31.9, 52.0, c.z + sin(a) * 31.9)
			box(inner, Vector3(0.2, 24.0, 1.2), M["blood_pool"], false, Basis(Vector3.UP, -a))
	# balcony ring (8 arcs) with launch pads to reach them
	for i in 8:
		var a := TAU * i / 8.0
		var center := Vector3(c.x + cos(a) * 29.5, 53.5, c.z + sin(a) * 29.5)
		box(center, Vector3(5.0, 1.0, 14.0), M["ash"], true, Basis(Vector3.UP, -a))
		brazier(Vector3(c.x + cos(a) * 31.0, 54, c.z + sin(a) * 31.0), Color(1.0, 0.2, 0.05))
	for i in 4:
		var a := TAU * i / 4.0
		pad(Vector3(c.x + cos(a) * 21.0, 40, c.z + sin(a) * 21.0), Vector3(c.x + cos(a) * 29.0, 54, c.z + sin(a) * 29.0), 58.0)
	# bone pillars (high ground over the hydra's heads)
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		var base := Vector3(c.x + cos(a) * 17.0, 40, c.z + sin(a) * 17.0)
		cyl(base, 2.6, 8.0, M["femurs"])
		pad(Vector3(c.x + cos(a) * 11.5, 40, c.z + sin(a) * 11.5), base + Vector3.UP * 8.0, 52.0)
		torch(base + Vector3(0, 8.4, 0) + Vector3(cos(a), 0, sin(a)) * 2.0, Color(1.0, 0.25, 0.05), 2.5, 10.0)
	glow(c + Vector3(0, 20, 0), Color(0.8, 0.08, 0.04), 2.5, 60.0)
	glow(c + Vector3(0, 3, 0), Color(1.0, 0.15, 0.05), 3.0, 30.0)
	blood(c, 24.0, 40, 3.5)
	skull_pile(c + Vector3(-28, 0, 4), 2.0, 14)
	skull_pile(c + Vector3(26, 0, -10), 2.0, 14)
	# the lip you drop in from
	blk(46, 62, 84, 88, -158, -146, M["basalt"])
	torch(Vector3(48, 89.2, -147), Color(1.0, 0.3, 0.05), 2.5, 10.0)
	torch(Vector3(48, 89.2, -157), Color(1.0, 0.3, 0.05), 2.5, 10.0)
	item("health", "heart", Vector3(50, 88, -152))
	item("armor", "ribcage", Vector3(52, 88, -148.5))
	item("ammo", "rockets", Vector3(54, 88, -155))
	item("ammo", "cells", Vector3(56, 88, -150))
	item("ammo", "bombs", Vector3(48, 88, -155))
	item("ammo", "stakes", Vector3(52, 88, -156))
	trig(Vector3(53, 90, -152), Vector3(14, 5, 12), func():
		Game.set_zone("maw")
		Game.player.set_checkpoint(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(50, 88.1, -152)))
		Game.hud.hint("Stock up. Then drop into the Maw.", 5.0))
	# respawning supplies for the fight
	var kinds := [["ammo", "shells", 20.0], ["ammo", "bullets", 20.0], ["ammo", "rockets", 25.0], ["ammo", "bombs", 25.0],
		["ammo", "cells", 25.0], ["health", "heart", 35.0], ["ammo", "stakes", 20.0], ["frenzy", "", 90.0]]
	for i in 8:
		var a := TAU * i / 8.0
		var k: Array = kinds[i]
		item(k[0], k[1], Vector3(c.x + cos(a) * 29.5, 54, c.z + sin(a) * 29.5), 0, k[2])
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		item("armor" if i % 2 == 0 else "health", "shard" if i % 2 == 0 else "vial", Vector3(c.x + cos(a) * 17.0, 48, c.z + sin(a) * 17.0), 0, 15.0)
		item("health", "vial", Vector3(c.x + cos(a + 0.4) * 24.0, 40, c.z + sin(a + 0.4) * 24.0), 0, 20.0)
	# the hydra sleeps beneath the floor
	boss = BossHydra.new()
	boss.arena_center = c
	boss.floor_y = c.y
	boss.arena_radius = 26.0
	boss.position = Vector3(c.x, 0, c.z)
	add_child(boss)
	trig(Vector3(c.x, 43, c.z), Vector3(56, 6, 56), func():
		Game.player.set_checkpoint(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(c.x - 24, 40.1, c.z)))
		Game.player.add_trauma(0.6)
		Game.callout("THE FLOOR IS BREATHING", Color(1.0, 0.1, 0.05))
		later(2.0, boss.activate))
