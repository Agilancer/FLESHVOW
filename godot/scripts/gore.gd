class_name Gore
## Blood, guts, decals and severed limbs. Everything here is pooled/capped so carnage stays cheap.

const MAX_DECALS := 380
const MAX_GIBS := 220
const MAX_LIMBS := 40

static var blood_mat: StandardMaterial3D
static var flesh_mat: StandardMaterial3D
static var bone_mat: StandardMaterial3D
static var stump_mat: StandardMaterial3D
static var mist_mat: StandardMaterial3D
static var fire_mat: StandardMaterial3D
static var smoke_mat: StandardMaterial3D
static var spark_mat: StandardMaterial3D
static var green_mat: StandardMaterial3D
static var droplet: SphereMesh
static var quad: QuadMesh
static var fire_quad: QuadMesh
static var smoke_quad: QuadMesh
static var spark_mesh: BoxMesh
static var meat_meshes: Array[Mesh] = []
static var bone_mesh: CapsuleMesh
static var splats: Array[ImageTexture] = []
static var hole_tex: ImageTexture
static var soft: GradientTexture2D
static var flash_tex: ImageTexture
static var flame_tex: ImageTexture
static var chip_mesh: BoxMesh
static var ember_mesh: QuadMesh
static var mote_mesh: QuadMesh
static var use_quads := false
static var _plane: PlaneMesh
static var _qmats := {}
static var decals: Array[Node3D] = []
static var decal_i := 0
static var gibs: Array[Node3D] = []
static var limbs: Array[Node3D] = []
static var _last_splat_snd := 0


## Forget pooled nodes (they die with the level on restart).
static func reset() -> void:
	decals.clear()
	decal_i = 0
	gibs.clear()
	limbs.clear()


static func init() -> void:
	soft = GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = g
	soft.width = 64
	soft.height = 64
	flash_tex = _make_flash()
	flame_tex = _make_flame()
	use_quads = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	_plane = PlaneMesh.new()
	_plane.size = Vector2(1, 1)

	blood_mat = StandardMaterial3D.new()
	blood_mat.albedo_color = Color(0.32, 0.0, 0.0)
	blood_mat.roughness = 0.15
	blood_mat.metallic_specular = 0.8
	flesh_mat = StandardMaterial3D.new()
	flesh_mat.albedo_color = Color(0.42, 0.06, 0.05)
	flesh_mat.roughness = 0.35
	flesh_mat.metallic_specular = 0.7
	bone_mat = StandardMaterial3D.new()
	bone_mat.albedo_color = Color(0.82, 0.76, 0.62)
	bone_mat.roughness = 0.6
	stump_mat = StandardMaterial3D.new()
	stump_mat.albedo_color = Color(0.3, 0.02, 0.02)
	stump_mat.roughness = 0.2
	green_mat = StandardMaterial3D.new()
	green_mat.albedo_color = Color(0.35, 0.5, 0.05)
	green_mat.roughness = 0.2
	green_mat.emission_enabled = true
	green_mat.emission = Color(0.2, 0.4, 0.0)
	mist_mat = _particle_mat(Color(0.45, 0.0, 0.0, 0.55), false)
	fire_mat = _particle_mat(Color(1.0, 0.55, 0.15, 1.0), true)
	smoke_mat = _particle_mat(Color(0.08, 0.06, 0.05, 0.6), false)
	spark_mat = StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color(1.0, 0.75, 0.3)
	spark_mat.vertex_color_use_as_albedo = true

	droplet = SphereMesh.new()
	droplet.radius = 0.035
	droplet.height = 0.07
	droplet.radial_segments = 6
	droplet.rings = 3
	droplet.material = blood_mat
	quad = QuadMesh.new()
	quad.size = Vector2(0.6, 0.6)
	quad.material = mist_mat
	fire_quad = QuadMesh.new()
	fire_quad.size = Vector2(1.0, 1.0)
	fire_quad.material = fire_mat
	smoke_quad = QuadMesh.new()
	smoke_quad.size = Vector2(1.4, 1.4)
	smoke_quad.material = smoke_mat
	spark_mesh = BoxMesh.new()
	spark_mesh.size = Vector3(0.02, 0.16, 0.02)
	spark_mesh.material = spark_mat
	chip_mesh = BoxMesh.new()
	chip_mesh.size = Vector3(0.04, 0.03, 0.05)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.22, 0.19, 0.17)
	cm.roughness = 0.9
	chip_mesh.material = cm
	ember_mesh = QuadMesh.new()
	ember_mesh.size = Vector2(0.09, 0.09)
	ember_mesh.material = additive_mat(soft, Color(1.0, 0.45, 0.12))
	mote_mesh = QuadMesh.new()
	mote_mesh.size = Vector2(0.35, 0.35)
	mote_mesh.material = additive_mat(soft, Color(1.0, 0.12, 0.08))
	bone_mesh = CapsuleMesh.new()
	bone_mesh.radius = 0.025
	bone_mesh.height = 0.22
	bone_mesh.material = bone_mat

	var noise := FastNoiseLite.new()
	noise.frequency = 3.0
	for i in 5:
		meat_meshes.append(_lump(noise, i))
	for i in 7:
		splats.append(_make_splat(1000 + i))
	hole_tex = _make_hole()


static func _particle_mat(c: Color, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.albedo_texture = soft
	m.disable_receive_shadows = true
	return m


## Additive, unshaded, billboarded particle material. Textures must be premultiplied (rgb fades to black).
static func additive_mat(tex: Texture2D, c: Color, billboard := BaseMaterial3D.BILLBOARD_PARTICLES) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = billboard
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.albedo_texture = _premul_soft() if tex == soft else tex
	m.disable_receive_shadows = true
	m.no_depth_test = false
	return m


static var _psoft: ImageTexture
static func _premul_soft() -> ImageTexture:
	if _psoft:
		return _psoft
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x, y).distance_to(Vector2(31.5, 31.5)) / 31.5
			var v := clampf(1.0 - d, 0.0, 1.0)
			v = v * v
			img.set_pixel(x, y, Color(v, v, v, v))
	img.generate_mipmaps()
	_psoft = ImageTexture.create_from_image(img)
	return _psoft


## Hot star burst with ragged spikes (premultiplied white-hot core -> warm rim).
static func _make_flash() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(63.5, 63.5)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var rays := []
	for i in 11:
		var a := i * TAU / 11.0 + r.randf_range(-0.18, 0.18)
		rays.append([Vector2.from_angle(a), r.randf_range(0.45, 1.0) * 62.0, r.randf_range(3.0, 7.0)])
	for y in n:
		for x in n:
			var p := Vector2(x, y) - c
			var d := p.length()
			var v := exp(-d * d / 140.0) * 1.3 + exp(-d / 16.0) * 0.4
			for ray in rays:
				var dir: Vector2 = ray[0]
				var along := p.dot(dir)
				var ln: float = ray[1]
				if along > 0.0 and along < ln:
					var t := along / ln
					var w: float = ray[2] * (1.0 - t)
					var perp := absf(p.cross(dir))
					v += clampf(1.0 - perp / maxf(w, 0.01), 0.0, 1.0) * pow(1.0 - t, 1.3) * 0.95
			v = clampf(v, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, pow(v, 1.25), pow(v, 2.2), v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Tongue of flame along V: v=0 at the muzzle, tapering ragged to v=1.
static func _make_flame() -> ImageTexture:
	var w := 32
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.08
	for y in h:
		var v := y / float(h - 1)
		var width := 0.5 * pow(sin(PI * pow(v, 0.55)), 0.9) * (1.0 - v * 0.35)
		for x in w:
			var u := absf(x / float(w - 1) - 0.5)
			var edge := clampf(1.0 - u / maxf(width, 0.001), 0.0, 1.0)
			var i := pow(edge, 1.4) * pow(1.0 - v, 0.9) * (0.7 + 0.45 * noise.get_noise_2d(x * 3.0, y))
			i = clampf(i * 1.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(i, pow(i, 1.3), pow(i, 2.4), i))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _lump(noise: FastNoiseLite, seed: int) -> Mesh:
	var sm := SphereMesh.new()
	sm.radius = 0.1
	sm.height = 0.2
	sm.radial_segments = 10
	sm.rings = 6
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	noise.seed = seed
	var squash := Vector3(randf_range(0.7, 1.4), randf_range(0.5, 1.0), randf_range(0.7, 1.5))
	for i in verts.size():
		var v := verts[i]
		var k := 1.0 + noise.get_noise_3dv(v * 4.0) * 0.6
		verts[i] = v * k * squash
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, flesh_mat)
	return m


static func _make_splat(seed: int) -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var blobs := []
	var c := Vector2(64, 64)
	blobs.append([c, r.randf_range(16.0, 26.0)])
	for i in r.randi_range(4, 7):
		blobs.append([c + Vector2(r.randf_range(-14, 14), r.randf_range(-14, 14)), r.randf_range(8.0, 16.0)])
	for i in r.randi_range(10, 18):
		var a := r.randf() * TAU
		var d := r.randf_range(22.0, 56.0)
		blobs.append([c + Vector2.from_angle(a) * d, r.randf_range(1.5, 6.0)])
	for s in r.randi_range(2, 4):
		var a := r.randf() * TAU
		var rad := 7.0
		for k in 9:
			var d := 18.0 + k * 5.0
			blobs.append([c + Vector2.from_angle(a) * d, rad])
			rad *= 0.78
	for b in blobs:
		var bc: Vector2 = b[0]
		var br: float = b[1]
		for y in range(maxi(0, int(bc.y - br - 2)), mini(size, int(bc.y + br + 3))):
			for x in range(maxi(0, int(bc.x - br - 2)), mini(size, int(bc.x + br + 3))):
				var dist := Vector2(x, y).distance_to(bc)
				var a := clampf((br - dist) / 1.8 + 0.5, 0.0, 1.0)
				if a > img.get_pixel(x, y).a:
					img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _make_hole() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x, y).distance_to(Vector2(15.5, 15.5))
			var a := clampf(1.0 - d / 15.0, 0.0, 1.0)
			a = a * a * 1.4
			img.set_pixel(x, y, Color(0.05, 0.04, 0.03, clampf(a, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func root() -> Node:
	return Game.level if Game.level else Engine.get_main_loop().current_scene


# ---------------------------------------------------------------- particles
static func _particles(pos: Vector3, mesh: Mesh, amount: int, life: float, dir: Vector3, spread: float, vmin: float, vmax: float, grav: float, smin := 0.5, smax := 1.5) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = maxi(amount, 1)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.92
	p.local_coords = false
	p.direction = dir if dir.length() > 0.01 else Vector3.UP
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = Vector3(0, -grav, 0)
	p.scale_amount_min = smin
	p.scale_amount_max = smax
	p.damping_min = 0.3
	p.damping_max = 1.2
	root().add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


static func burst(pos: Vector3, dir: Vector3, amount := 30, power := 1.0, decal_rays := 3) -> void:
	_particles(pos, droplet, amount, 1.3, dir, 55.0, 2.0 * power, 8.0 * power, 16.0, 0.5, 1.9)
	if amount >= 20:
		mist(pos, 0.6 + power * 0.4, mini(amount / 4, 12))
	for i in decal_rays:
		var d := (dir * 0.5 + Vector3(randf_range(-1, 1), randf_range(-1.2, 0.2), randf_range(-1, 1))).normalized()
		splat_ray(pos, d, 3.0 + power * 2.0, randf_range(0.5, 1.2) * (0.7 + power * 0.4))
	splat_ray(pos, Vector3.DOWN, 6.0, randf_range(0.6, 1.4) * (0.6 + power * 0.5))


## Directed jet of droplets (exit wounds, arterial spray).
static func spray(pos: Vector3, dir: Vector3, amount := 16, power := 1.0) -> void:
	_particles(pos, droplet, amount, 0.9, dir, 18.0, 4.0 * power, 11.0 * power, 14.0, 0.5, 1.5)
	splat_ray(pos, (dir + Vector3.DOWN * 0.2).normalized(), 5.0 + power * 3.0, randf_range(0.7, 1.4) * power)


## Cheap airborne meat and bone shrapnel (no physics) layered over the real gibs.
static func gib_spray(pos: Vector3, dir: Vector3, power := 1.0) -> void:
	var d := (dir * 0.5 + Vector3.UP).normalized()
	var m := _particles(pos, meat_meshes.pick_random(), int(18 + 10 * power), 1.2, d, 75.0, 4.0 * power, 13.0 * power, 20.0, 0.5, 1.6 * sqrt(power))
	m.angular_velocity_min = -900.0
	m.angular_velocity_max = 900.0
	var b := _particles(pos, bone_mesh, int(6 + 4 * power), 1.1, d, 80.0, 5.0 * power, 14.0 * power, 20.0, 0.6, 1.3)
	b.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)


## A column of blood that keeps pumping for a moment after something comes apart.
static func fountain(pos: Vector3, dir: Vector3, size := 1.0) -> void:
	var p := _particles(pos, droplet, int(70 * size), 0.9, (Vector3.UP * 2.0 + dir).normalized(), 22.0, 4.0 * size, 9.0 * size, 15.0, 0.7, 1.8)
	p.explosiveness = 0.0
	p.lifetime = 0.8
	for i in 4:
		splat_ray(pos + Vector3.UP * 0.5, Vector3(randf_range(-1, 1), -1.0, randf_range(-1, 1)).normalized(), 5.0, randf_range(1.2, 2.4) * size)


static func mist(pos: Vector3, size := 1.0, amount := 8) -> void:
	var p := _particles(pos, quad, amount, 0.9, Vector3.UP, 180.0, 0.4 * size, 2.0 * size, 0.6, size * 0.8, size * 2.2)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.5, 0.0, 0.0, 0.7))
	ramp.set_color(1, Color(0.2, 0.0, 0.0, 0.0))
	p.color_ramp = ramp


static func green_burst(pos: Vector3, amount := 40, power := 1.0) -> void:
	var m := droplet.duplicate() as SphereMesh
	m.material = green_mat
	_particles(pos, m, amount, 1.4, Vector3.UP, 120.0, 3.0 * power, 9.0 * power, 14.0, 0.7, 2.4)
	var p := _particles(pos, quad, 14, 2.5, Vector3.UP, 180.0, 0.5, 2.5 * power, -0.3, 2.0 * power, 4.0 * power)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.3, 0.45, 0.05, 0.6))
	ramp.set_color(1, Color(0.15, 0.25, 0.0, 0.0))
	p.color_ramp = ramp


static func sparks(pos: Vector3, normal: Vector3, amount := 8) -> void:
	var p := _particles(pos, spark_mesh, amount, 0.35, normal, 70.0, 4.0, 11.0, 12.0, 0.6, 1.4)
	p.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)


static func dust(pos: Vector3, normal: Vector3) -> void:
	var p := _particles(pos, smoke_quad, 4, 0.9, normal, 40.0, 0.5, 1.6, -0.2, 0.2, 0.5)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.3, 0.27, 0.24, 0.5))
	ramp.set_color(1, Color(0.3, 0.27, 0.24, 0.0))
	p.color_ramp = ramp


## Bullet impact: chips of stone, a few embers, a puff.
static func impact(pos: Vector3, normal: Vector3) -> void:
	var c := _particles(pos + normal * 0.03, chip_mesh, 5, 0.7, normal, 55.0, 2.0, 6.0, 18.0, 0.4, 1.2)
	c.angular_velocity_min = -720.0
	c.angular_velocity_max = 720.0
	var e := _particles(pos + normal * 0.05, ember_mesh, 6, 0.45, normal, 65.0, 2.5, 7.5, 9.0, 0.5, 1.2)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1))
	ramp.set_color(1, Color(0, 0, 0))
	e.color_ramp = ramp


## Glowing embers drifting up (kills, fire, foundry ambience).
static func embers(pos: Vector3, amount := 12, spread := 0.5, color := Color(1.0, 0.45, 0.12)) -> void:
	var p := _particles(pos, ember_mesh, amount, 1.4, Vector3.UP, 70.0, 0.8, 3.5, -1.5, 0.5, 1.4)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(0, 0, 0))
	p.color_ramp = ramp


static func fire_puff(pos: Vector3, size := 1.0, amount := 10, color := Color(1, 0.55, 0.15)) -> void:
	var p := _particles(pos, fire_quad, amount, 0.6, Vector3.UP, 180.0, 0.5 * size, 3.0 * size, -2.0, 0.6 * size, 1.5 * size)
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color.r * 0.3, color.g * 0.1, 0.0, 0.0))
	p.color_ramp = ramp


static func explosion_fx(pos: Vector3, radius: float) -> void:
	fire_puff(pos, radius * 0.55, 26)
	var s := _particles(pos, smoke_quad, 14, 2.2, Vector3.UP, 180.0, 1.0, radius * 1.1, -1.0, radius * 0.4, radius * 0.9)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.1, 0.07, 0.05, 0.75))
	ramp.set_color(1, Color(0.05, 0.04, 0.03, 0.0))
	s.color_ramp = ramp
	sparks(pos, Vector3.UP, 26)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.omni_range = radius * 3.5
	light.light_energy = 7.0
	root().add_child(light)
	light.global_position = pos + Vector3.UP * 0.5
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.45)
	tw.tween_callback(light.queue_free)
	var hit := Game.world_ray(pos + Vector3.UP * 0.3, pos + Vector3.DOWN * radius)
	if hit:
		decal(hit.position, hit.normal, radius * 1.2, Color(0.04, 0.03, 0.03, 0.9))


# ---------------------------------------------------------------- decals
static func splat_ray(from: Vector3, dir: Vector3, dist: float, size: float) -> void:
	var hit := Game.world_ray(from, from + dir * dist)
	if hit:
		decal(hit.position, hit.normal, size)


const BLOOD_SHADES := [Color(0.55, 0.01, 0.01), Color(0.45, 0.0, 0.0), Color(0.36, 0.01, 0.01), Color(0.6, 0.04, 0.02)]


static func _new_decal() -> Node3D:
	if use_quads:
		# Compatibility renderer (web) has no Decal support: use thin lit quads instead.
		var mi := MeshInstance3D.new()
		mi.mesh = _plane
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi
	var d := Decal.new()
	d.cull_mask = 1
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.normal_fade = 0.35
	return d


static func _quad_mat(tex: Texture2D, color: Color) -> StandardMaterial3D:
	var key := "%d_%s" % [tex.get_instance_id(), color.to_html()]
	if _qmats.has(key):
		return _qmats[key]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	m.albedo_color = color
	m.roughness = 0.18 if tex != hole_tex else 0.9
	m.metallic_specular = 0.7
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	_qmats[key] = m
	return m


static func decal(pos: Vector3, normal: Vector3, size: float, color := Color(-1, 0, 0), texture: Texture2D = null) -> void:
	var d: Node3D
	if decals.size() < MAX_DECALS:
		d = _new_decal()
		root().add_child(d)
		decals.append(d)
	else:
		var i := decal_i % MAX_DECALS
		decal_i += 1
		d = decals[i]
		if not is_instance_valid(d):
			d = _new_decal()
			root().add_child(d)
			decals[i] = d
	var tex: Texture2D = texture if texture else splats.pick_random()
	if color.r < 0.0:
		color = BLOOD_SHADES.pick_random()
		color.a = 0.95
	var y := normal.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.y) > 0.9 else Vector3.UP).normalized()
	x = x.rotated(y, randf() * TAU)
	var z := x.cross(y)
	if use_quads:
		var mi := d as MeshInstance3D
		mi.material_override = _quad_mat(tex, color)
		mi.global_transform = Transform3D(Basis(x * size, y, z * size), pos + y * (0.012 + (decal_i % 24) * 0.0006))
		return
	var dc := d as Decal
	dc.texture_albedo = tex
	dc.modulate = color
	dc.size = Vector3(size, 0.5, size)
	dc.global_transform = Transform3D(Basis(x, y, z), pos + y * 0.05)


static func bullet_hole(pos: Vector3, normal: Vector3) -> void:
	decal(pos, normal, randf_range(0.12, 0.2), Color(1, 1, 1, 0.9), hole_tex)


# ---------------------------------------------------------------- gibs
static func _track(list: Array[Node3D], n: Node3D, cap: int) -> void:
	list.append(n)
	while list.size() > cap:
		var old: Node3D = list.pop_front()
		if is_instance_valid(old):
			old.queue_free()


static func meat(pos: Vector3, vel: Vector3, size := 0.12, bone := false) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = Game.L_GIB
	rb.collision_mask = Game.L_WORLD
	rb.mass = 0.4
	rb.contact_monitor = true
	rb.max_contacts_reported = 1
	rb.add_to_group("gibs")
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = size * 0.75
	cs.shape = sh
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = bone_mesh if bone else meat_meshes.pick_random()
	mi.scale = Vector3.ONE * (size / 0.1) * (1.0 if not bone else 1.4)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rb.add_child(mi)
	root().add_child(rb)
	rb.global_position = pos
	rb.linear_velocity = vel
	rb.angular_velocity = Vector3(randf_range(-15, 15), randf_range(-15, 15), randf_range(-15, 15))
	var hits := [0]
	rb.body_entered.connect(func(_b):
		hits[0] += 1
		if hits[0] <= 2 and rb.linear_velocity.length() > 2.0:
			splat_ray(rb.global_position + Vector3.UP * 0.2, Vector3.DOWN, 1.0, randf_range(0.3, 0.7) * size / 0.12)
			var now := Time.get_ticks_msec()
			if now - _last_splat_snd > 70:
				_last_splat_snd = now
				Game.snd("squelch", rb.global_position, -8.0, 1.2, 0.2))
	_track(gibs, rb, MAX_GIBS)
	if randf() < 0.35:
		trail(rb, 0.8)
	return rb


static func trail(n: Node3D, life: float) -> void:
	var p := CPUParticles3D.new()
	p.mesh = droplet
	p.amount = 16
	p.lifetime = 0.6
	p.local_coords = false
	p.gravity = Vector3(0, -12, 0)
	p.initial_velocity_max = 0.5
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.0
	n.add_child(p)
	p.emitting = true
	var pid := p.get_instance_id()
	n.get_tree().create_timer(life).timeout.connect(func():
		var o := instance_from_id(pid) as CPUParticles3D
		if o:
			o.emitting = false)


static func chunks(pos: Vector3, count: int, power := 1.0, size := 0.12, up := 4.0) -> void:
	for i in count:
		var v := Vector3(randf_range(-1, 1), randf_range(0.2, 1.2), randf_range(-1, 1)).normalized() * randf_range(3.0, 9.0) * power
		v.y += up
		meat(pos + Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.4), randf_range(-0.3, 0.3)), v, size * randf_range(0.6, 1.5), randf() < 0.22)


## Severed limb: a frozen copy of the creature with every bone but the cut subtree collapsed.
static func limb(scene: PackedScene, live_model: Node3D, live_skel: Skeleton3D, cut: int, vel: Vector3, already_cut: Array) -> Node3D:
	if cut < 0:
		return null
	var copy: Node3D = scene.instantiate()
	for ap in copy.find_children("*", "AnimationPlayer", true, false):
		ap.get_parent().remove_child(ap)
		ap.free()
	var sks := copy.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		copy.free()
		return null
	var sk: Skeleton3D = sks[0]
	for i in sk.get_bone_count():
		sk.set_bone_pose_position(i, live_skel.get_bone_pose_position(i))
		sk.set_bone_pose_rotation(i, live_skel.get_bone_pose_rotation(i))
		sk.set_bone_pose_scale(i, Vector3.ONE)
	var g := live_skel.get_bone_global_pose(cut)
	sk.set_bone_parent(cut, -1)
	sk.set_bone_pose_position(cut, g.origin)
	sk.set_bone_pose_rotation(cut, g.basis.get_rotation_quaternion())
	for i in sk.get_bone_count():
		if (sk.get_bone_parent(i) == -1 and i != cut) or (i != cut and already_cut.has(i)):
			sk.set_bone_pose_scale(i, Vector3.ONE * 0.0001)
	# physical body sized to the limb
	var leaf := cut
	while sk.get_bone_children(leaf).size() > 0:
		leaf = sk.get_bone_children(leaf)[0]
	var xf := live_skel.global_transform
	var p0 := xf * g.origin
	var p1 := xf * live_skel.get_bone_global_pose(leaf).origin
	var length := maxf(p0.distance_to(p1), 0.15)
	var rb := RigidBody3D.new()
	rb.collision_layer = Game.L_GIB
	rb.collision_mask = Game.L_WORLD
	rb.mass = 2.0
	rb.add_to_group("gibs")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = clampf(length * 0.16, 0.05, 1.5)
	cap.height = maxf(length, cap.radius * 2.0 + 0.01)
	cs.shape = cap
	rb.add_child(cs)
	root().add_child(rb)
	var axis := (p1 - p0).normalized() if p1.distance_to(p0) > 0.01 else Vector3.UP
	var bx := axis.cross(Vector3.FORWARD if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	rb.global_transform = Transform3D(Basis(bx, axis, bx.cross(axis)), (p0 + p1) * 0.5)
	rb.add_child(copy)
	copy.global_transform = live_model.global_transform
	for mi: MeshInstance3D in copy.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 4.0
	rb.linear_velocity = vel
	rb.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	rb.contact_monitor = true
	rb.max_contacts_reported = 1
	var hits := [0]
	rb.body_entered.connect(func(_b):
		hits[0] += 1
		if hits[0] <= 3:
			splat_ray(rb.global_position + Vector3.UP * 0.3, Vector3.DOWN, 2.0, randf_range(0.6, 1.2) * maxf(length, 0.5)))
	trail(rb, 2.5)
	_track(limbs, rb, MAX_LIMBS)
	return rb


## Blood fountain + wet cap where a limb used to be.
static func stump(skel: Skeleton3D, cut: int, size: float, duration := 3.0) -> void:
	var parent := skel.get_bone_parent(cut)
	if parent < 0:
		return
	var att := BoneAttachment3D.new()
	skel.add_child(att)
	att.bone_idx = parent
	var rel := skel.get_bone_global_pose(parent).affine_inverse() * skel.get_bone_global_pose(cut)
	var holder := Node3D.new()
	att.add_child(holder)
	holder.position = rel.origin
	var cap := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 1.4
	sm.material = stump_mat
	cap.mesh = sm
	holder.add_child(cap)
	var p := CPUParticles3D.new()
	p.mesh = droplet
	p.amount = 90
	p.lifetime = 1.0
	p.local_coords = false
	var out := rel.origin.normalized() if rel.origin.length() > 0.001 else Vector3.UP
	p.direction = out
	p.spread = 18.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	holder.add_child(p)
	p.emitting = true
	var pid := p.get_instance_id()
	skel.get_tree().create_timer(duration).timeout.connect(func():
		var o := instance_from_id(pid) as CPUParticles3D
		if o:
			o.emitting = false)
