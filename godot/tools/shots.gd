extends Node
## Rendered screenshot tour: run with `-- --shots <out_dir>`.

var G: Node
var p: Player
var out := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shots")
	out = args[i + 1] if i >= 0 and i + 1 < args.size() else OS.get_user_data_dir()
	_run()


func wait(n: int) -> void:
	for k in n:
		await get_tree().physics_frame
		if p:
			p.hp = 100.0
			p.dead = false


func look(yaw_deg: float, pitch_deg: float) -> void:
	p.rotation.y = deg_to_rad(yaw_deg)
	p.head.rotation.x = deg_to_rad(pitch_deg)


func aim_at(target: Vector3) -> void:
	var d := target - p.camera.global_position
	p.rotation.y = atan2(-d.x, -d.z)
	p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func put(pos: Vector3, yaw: float, pitch: float, frames := 40) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = pos
	look(yaw, pitch)
	await wait(frames)
	look(yaw, pitch)


func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(1280, 720)
	img.save_jpg(out.path_join(name + ".jpg"), 0.85)
	print("shot ", name)


func _run() -> void:
	await wait(40)
	G = get_tree().root.get_node("Game")
	p = G.player
	var w := p.weapons
	if "--title" in OS.get_cmdline_user_args():
		var m := Menu.new()
		G.level.add_child(m)
		await wait(90)
		await snap("00_title")
		m._show_howto("title")
		await wait(10)
		await snap("00b_howto")
		m._show_ready("CLICK TO DESCEND", "The Charnel Gate awaits")
		await RenderingServer.frame_post_draw
		await snap("00c_ready")
		get_tree().paused = false
		get_tree().quit()
		return
	if "--flash" in OS.get_cmdline_user_args():
		await _flash_frames()
		get_tree().quit()
		return
	if "--horde" in OS.get_cmdline_user_args():
		await _horde()
		get_tree().quit()
		return
	if "--hordecamp" in OS.get_cmdline_user_args():
		await put(Vector3(0, 0.1, 62), 0, -2, 20)
		G.level._gate_ambush()
		await _carnage("campaign", 1500)
		get_tree().quit()
		return
	if "--maw" in OS.get_cmdline_user_args():
		w.give("exsang")
		await _maw()
		get_tree().quit()
		return
	await snap("01_corridor")
	await put(Vector3(0, 0.1, 77), 0, -4)
	await snap("02_hall")
	await put(Vector3(0, 0.1, 63), 180, 4)
	await snap("02b_hall_doors")
	await put(Vector3(0, 0.1, 92), 180, 2)
	await snap("02c_corridor_door")
	w.give("scatter")
	await put(Vector3(0, 0.1, 62), 0, -2, 20)
	G.level._gate_ambush()
	await wait(150)
	var e := _nearest()
	if e:
		aim_at(e.aim_point())
		for k in 3:
			w._cd = 0.0
			w._fire_primary(w.DEFS["scatter"])
			if k == 1:
				await snap("03a_flash")
			await wait(6)
		await wait(4)
	await snap("03_ambush_gore")
	# dismemberment close-up
	var z := Enemy.spawn("walker", p.global_position + (-p.global_basis.z) * 4.0, p.rotation.y + PI, "normal")
	await wait(20)
	z.max_hp = 2000.0
	z.hp = 2000.0
	for part in ["arm_l", "thigh_r", "fore_r"]:
		if is_instance_valid(z):
			z.take_hit(part, 45.0, z.aim_point(), -p.global_basis.z, {"weapon": "scatter", "sever": 1.0})
	await wait(25)
	if is_instance_valid(z):
		aim_at(z.global_position + Vector3.UP * 0.6)
	await snap("04_crawler")
	# fen
	await put(Vector3(0, -8.9, 22), 0, -10)
	G.level._enter_fen()
	await wait(30)
	await snap("05_fen")
	await put(Vector3(16, -9.9, -4), 90, -4)
	await snap("06_bloater")
	await put(Vector3(0, -9.9, -16), 180, 60)
	await snap("07_gullet_up")
	# foundry
	w.give("chewer")
	w.select("chewer")
	await wait(20)
	for k in 2:
		w._cd = 0.0
		w._fire_primary(w.DEFS["chewer"])
		await wait(1)
	await snap("07b_chewer_flash")
	w.give("impaler")
	await put(Vector3(0, 40.1, -34), 0, -6)
	await snap("08_foundry")
	await put(Vector3(-33, 48.1, -40), -150, -18)
	await snap("09_catwalk")
	# belfry
	w.give("skullcaster")
	await put(Vector3(0, 92.1, -98), 0, 6)
	G.level._enter_belfry()
	await wait(30)
	await snap("10_belfry")
	await put(Vector3(0, 112.1, -158), 0, 12)
	await snap("11_bell")
	G.level._raise_maw_bridge()
	await wait(260)
	await put(Vector3(6, 112.1, -164), -110, -12)
	await snap("12_bridge")
	# maw
	for en in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(en):
			en.queue_free()
	await wait(5)
	w.give("exsang")
	await _maw()
	print("SHOTS DONE")
	get_tree().quit()


func _maw() -> void:
	await put(Vector3(52, 88.1, -152), -90, -30)
	await snap("13_maw_lip")
	await put(Vector3(66, 40.1, -150), -90, 8)
	G.level.boss.activate()
	await wait(330)
	aim_at(G.level.boss.aim_point())
	await snap("14_hydra")
	await wait(150)
	aim_at(G.level.boss.aim_point())
	await snap("15_hydra_b")
	await put(Vector3(78, 48.2, -138), -130, -5, 10)
	aim_at(G.level.boss.aim_point())
	await wait(2)
	await snap("16_hydra_pillar")


func _nearest() -> Node3D:
	var best: Node3D = null
	var bd := 1e9
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.is_dead():
			var d: float = e.global_position.distance_to(p.global_position)
			if d < bd:
				bd = d
				best = e
	return best


func _horde() -> void:
	var w := p.weapons
	for id in ["grinder", "skullcaster"]:
		w.give(id)
	await _carnage("horde", 2400)


## Fight automatically for `frames`, snapping the carnage and logging load.
func _carnage(tag: String, frames: int) -> void:
	var w := p.weapons
	var guns := ["scatter", "grinder", "chewer", "skullcaster"]
	var gi := 0
	var shot_i := 0
	for f in frames:
		await get_tree().physics_frame
		p.hp = 100.0
		p.dead = false
		if f % 240 == 0:
			gi = (gi + 1) % guns.size()
			if w.owned.has(guns[gi]):
				w.select(guns[gi])
		var e := _nearest()
		if e and e.global_position.distance_to(p.global_position) < 9.0:
			aim_at(e.aim_point())
			var d: Dictionary = w.DEFS[w.current] if w.current != "" else {}
			if not d.is_empty() and w._cd <= 0.0:
				if w.current == "grinder":
					w._spin = 1.0
				w._fire_primary(d)
		for k in w.ammo.keys():
			w.ammo[k] = w.AMMO_MAX[k]
		if f % 300 == 150:
			shot_i += 1
			await snap("%s_%02d" % [tag, shot_i])
			print("[%s] f=%d fps=%d alive=%d kills=%d score=%d gibs=%d nodes=%d" % [tag, f, Engine.get_frames_per_second(),
				get_tree().get_nodes_in_group("enemies").size(), G.kills, G.score, G.gibs_made, get_tree().get_node_count()])


## Frame-by-frame muzzle flash strips for every gun.
func _flash_frames() -> void:
	var w := p.weapons
	await put(Vector3(0, 0.1, 66), 0, 0, 30)
	for id in ["chewer", "scatter", "grinder", "skullcaster"]:
		w.give(id)
		w.select(id)
		await wait(30)
		w._cd = 0.0
		w._fire_primary(w.DEFS[id])
		for f in 6:
			await snap("flash_%s_%d" % [id, f])
		await wait(20)
