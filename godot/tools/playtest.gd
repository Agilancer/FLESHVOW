extends Node
## Headless scripted playtest: walks every zone, fires every weapon, kills every enemy type, fights the boss.

var G: Node
var p: Player


func _ready() -> void:
	_run()


func wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func aim_at(target: Vector3) -> void:
	var from := p.camera.global_position
	var d := target - from
	p.rotation.y = atan2(-d.x, -d.z)
	p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func nearest_enemy() -> Node3D:
	var best: Node3D = null
	var bd := 1e9
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.is_dead():
			var dd: float = e.global_position.distance_to(p.global_position)
			if dd < bd:
				bd = dd
				best = e
	return best


func fire_all(label: String) -> void:
	var w := p.weapons
	for id in w.ORDER:
		w.select(id)
		await wait(20)
		for k in 6:
			var e := nearest_enemy()
			if e:
				aim_at(e.aim_point())
			w._cd = 0.0
			if id == "exsang":
				w._set_beam(true)
				for j in 10:
					w._beam_tick(1.0 / 60.0)
					await wait(1)
				w._set_beam(false)
			elif id == "grinder":
				w._spin = 1.0
				w._fire_primary(w.DEFS[id])
			else:
				w._fire_primary(w.DEFS[id])
			await wait(4)
		w._cd = 0.0
		if w.DEFS[id]["alt"] != "spin":
			w._fire_alt(w.DEFS[id])
		await wait(30)
		p.hp = 100.0
		p.dead = false
	print("[%s] fired all weapons; kills=%d total=%d alive=%d" % [label, G.kills, G.total_enemies, get_tree().get_nodes_in_group("enemies").size()])


func go(pos: Vector3, frames := 60) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = pos
	await wait(frames)


func _run() -> void:
	await wait(30)
	G = get_tree().root.get_node("Game")
	p = G.player
	print("player=", p != null, " enemies=", G.total_enemies, " nodes=", get_tree().get_node_count())
	var w := p.weapons
	for id in w.ORDER:
		w.give(id)
	for k in w.ammo:
		w.add_ammo(k, 999)
	# --- A
	await go(Vector3(0, 0.2, 58), 90)
	print("[gate] ambush fired; alive=", get_tree().get_nodes_in_group("enemies").size())
	await wait(800)
	await fire_all("gate")
	# brute force: kill everything in each zone with direct hits so encounters resolve
	await nuke("gate")
	await wait(60)
	print("[gate] exit barrier y=", G.level._gate_out.position.y)
	# --- B
	await go(Vector3(0, -4, 33), 30)
	await go(Vector3(0, -8.9, 21), 30)
	await go(Vector3(0, -10.9, 2), 120)
	await fire_all("fen")
	await nuke("fen")
	# ride the Gullet pad
	await go(Vector3(0, -9.9, -19), 240)
	print("[gullet] after pad: pos=", p.global_position)
	# --- C
	await go(Vector3(0, 40.2, -36), 900)
	await fire_all("foundry")
	await nuke("foundry")
	await wait(60)
	await go(Vector3(0, 56.2, -82), 260)
	print("[chimney] after pad: pos=", p.global_position)
	# --- D
	await go(Vector3(0, 92.2, -100), 60)
	await go(Vector3(-18, 95.2, -124), 200)
	print("[belfry pad] pos=", p.global_position)
	await go(Vector3(0, 112.2, -164), 800)
	await fire_all("belfry")
	await nuke("belfry")
	await wait(300)
	print("[bridge] y=", G.level._maw_bridge.position.y)
	# --- E
	await go(Vector3(50, 88.2, -152), 30)
	await go(Vector3(70, 40.2, -150), 400)
	var b: BossHydra = G.level.boss
	print("[boss] state=", b.state, " phase=", b.phase, " pos=", b.global_position)
	await fire_all("boss")
	for h in ["l", "m", "r"]:
		b.take_hit("head_" + h, 2000.0, b.aim_point(), Vector3.FORWARD, {"weapon": "test", "sever": 1.0})
		await wait(10)
	print("[boss] after heads: state=", b.state)
	await wait(120)
	for i in 30:
		b.take_hit("heart", 200.0, b.aim_point(), Vector3.FORWARD, {"weapon": "test", "sever": 1.0})
		await wait(2)
	print("[boss] after heart: state=", b.state, " hp=", b.heart_hp, " phase=", b.phase)
	await wait(900)
	print("[boss] final state=", b.state, " boss_dead=", G.boss_dead, " won=", p.won)
	print("DONE kills=", G.kills, " nodes=", get_tree().get_node_count())
	get_tree().quit()


func nuke(label: String) -> void:
	for round in 4:
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and not e.is_dead():
				var parts: Array = ["head", "arm_l", "thigh_r", "chest"]
				for part in parts:
					if is_instance_valid(e) and not e.is_dead():
						e.take_hit(part, 90.0, e.aim_point(), Vector3.FORWARD, {"weapon": "scatter", "sever": 1.0})
		await wait(60)
		G.explode(p.global_position + Vector3(0, 0, -6), 6.0, 50.0, true)
		await wait(30)
		p.hp = 100.0
		p.dead = false
	print("[%s] nuked; kills=%d alive=%d gibs=%d" % [label, G.kills, get_tree().get_nodes_in_group("enemies").size(), get_tree().get_nodes_in_group("gibs").size()])
