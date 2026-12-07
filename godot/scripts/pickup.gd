class_name Pickup
extends Area3D
## Floating, spinning loot: weapons, ammo, ichor, hearts, bone armour, and the Skull of Wrath.

const AMMO_COLORS := {"bullets": Color(1.0, 0.75, 0.2), "shells": Color(0.9, 0.15, 0.1), "stakes": Color(0.55, 0.6, 0.7),
	"bombs": Color(0.45, 0.9, 0.1), "rockets": Color(1.0, 0.45, 0.1), "cells": Color(0.9, 0.0, 0.1)}
const AMMO_AMOUNTS := {"bullets": 50, "shells": 10, "stakes": 10, "bombs": 6, "rockets": 5, "cells": 60}

var kind := "ammo"
var item := "bullets"
var amount := 0
var respawn := 0.0
var _visual: Node3D
var _t := 0.0
var _base_y := 0.0
var _taken := false


static func make(k: String, it := "", amt := 0, resp := 0.0) -> Pickup:
	var p := Pickup.new()
	p.kind = k
	p.item = it
	p.amount = amt
	p.respawn = resp
	return p


func _ready() -> void:
	collision_layer = Game.L_TRIGGER
	collision_mask = Game.L_PLAYER
	monitorable = false
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.0
	cs.shape = sh
	cs.position.y = 0.6
	add_child(cs)
	_t = randf() * 10.0
	_visual = Node3D.new()
	add_child(_visual)
	_visual.position.y = 0.7
	_build()
	body_entered.connect(_on_body)


func _build() -> void:
	var light_c := Color(1, 0.6, 0.3)
	match kind:
		"weapon":
			var d: Dictionary = WeaponSystem.DEFS[item]
			var src: Node3D = Game.scene("res://assets/guns/%s.glb" % d["src"]).instantiate()
			var gun: Node3D = src.get_node(d["node"])
			src.remove_child(gun)
			src.queue_free()
			gun.owner = null
			_visual.add_child(gun)
			gun.scale = Vector3.ONE * 0.3
			gun.position = Vector3(0, -0.15, -0.5)
			light_c = Color(1.0, 0.5, 0.15)
			_label(d["name"], Color(1.0, 0.7, 0.35))
		"ammo":
			var mi := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.55, 0.35, 0.38)
			b.material = Game.mat("rust_1", 1.0, Color(0.6, 0.55, 0.5), 0.6)
			mi.mesh = b
			_visual.add_child(mi)
			var stripe := MeshInstance3D.new()
			var sb := BoxMesh.new()
			sb.size = Vector3(0.57, 0.08, 0.4)
			sb.material = Game.flat_mat(AMMO_COLORS[item], 3.0)
			stripe.mesh = sb
			_visual.add_child(stripe)
			light_c = AMMO_COLORS[item]
			if amount <= 0:
				amount = AMMO_AMOUNTS[item]
			_label(WeaponSystem.AMMO_NAME[item], AMMO_COLORS[item])
		"health":
			match item:
				"vial":
					_visual.add_child(_capsule(0.09, 0.32, Game.flat_mat(Color(0.8, 0.02, 0.02, 0.85), 2.5, 0.1)))
					amount = 15
				"heart":
					_visual.add_child(_lump(0.28, Game.flat_mat(Color(0.6, 0.02, 0.03), 1.5, 0.2)))
					amount = 40
				"blackheart":
					_visual.add_child(_lump(0.45, Game.flat_mat(Color(0.05, 0.0, 0.0), 0.0, 0.1)))
					amount = 100
					_label("BLACK HEART", Color(0.9, 0.1, 0.1))
			light_c = Color(1.0, 0.1, 0.05)
		"armor":
			var sk: Node3D = Game.scene("res://assets/bm/skulls/skull_0%d.glb" % randi_range(1, 8)).instantiate()
			_visual.add_child(sk)
			match item:
				"shard":
					sk.scale = Vector3.ONE * 1.4
					amount = 5
				"ribcage":
					sk.scale = Vector3.ONE * 3.0
					amount = 50
					_label("OSSUARY MAIL", Color(0.9, 0.85, 0.7))
				"plate":
					sk.scale = Vector3.ONE * 4.0
					amount = 100
					_label("REGENT'S SKULLPLATE", Color(1.0, 0.85, 0.4))
			light_c = Color(0.9, 0.85, 0.7)
		"frenzy":
			var sk: Node3D = Game.scene("res://assets/bm/skulls/skull_07.glb").instantiate()
			sk.scale = Vector3.ONE * 3.5
			_visual.add_child(sk)
			for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
				mi.material_overlay = Game.flat_mat(Color(1, 0.05, 0.0, 0.45), 4.0, 0.5, true)
			var f := CPUParticles3D.new()
			f.mesh = Gore.fire_quad
			f.amount = 24
			f.lifetime = 0.7
			f.gravity = Vector3(0, 3, 0)
			f.scale_amount_min = 0.3
			f.scale_amount_max = 0.7
			f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			f.emission_sphere_radius = 0.3
			_visual.add_child(f)
			light_c = Color(1, 0.1, 0.0)
			_label("SKULL OF WRATH", Color(1, 0.2, 0.05))
	var l := OmniLight3D.new()
	l.light_color = light_c
	l.light_energy = 1.2 if kind != "weapon" else 2.0
	l.omni_range = 3.5
	add_child(l)
	l.position.y = 1.0
	# rising glints so pickups read from across a room
	var g := CPUParticles3D.new()
	g.mesh = Gore.ember_mesh
	g.amount = 10
	g.lifetime = 1.4
	g.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	g.emission_ring_axis = Vector3.UP
	g.emission_ring_radius = 0.45
	g.emission_ring_inner_radius = 0.3
	g.emission_ring_height = 0.1
	g.direction = Vector3.UP
	g.spread = 10.0
	g.initial_velocity_min = 0.3
	g.initial_velocity_max = 0.8
	g.gravity = Vector3.ZERO
	g.scale_amount_min = 0.4
	g.scale_amount_max = 0.9
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	gr.colors = PackedColorArray([Color.BLACK, light_c, Color.BLACK])
	g.color_ramp = gr
	add_child(g)
	g.position.y = 0.3


func _capsule(r: float, h: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.material = m
	mi.mesh = c
	return mi


func _lump(s: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Gore.meat_meshes[0]
	mi.material_override = m
	mi.scale = Vector3.ONE * s / 0.1
	return mi


func _label(t: String, c: Color) -> void:
	var l := Label3D.new()
	l.text = t
	l.font_size = 40
	l.pixel_size = 0.005
	l.modulate = c
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 1.55
	l.no_depth_test = false
	add_child(l)


func _process(delta: float) -> void:
	_t += delta
	_visual.rotation.y += delta * 1.6
	_visual.position.y = 0.7 + sin(_t * 2.2) * 0.12
	if kind == "health" and item != "vial":
		var s := 1.0 + absf(sin(_t * 4.0)) * 0.12
		_visual.scale = Vector3.ONE * s


func _on_body(b: Node) -> void:
	if _taken or not (b is Player) or b.dead:
		return
	var p := b as Player
	var ok := false
	var msg := ""
	match kind:
		"weapon":
			ok = p.weapons.give(item)
			msg = WeaponSystem.DEFS[item]["name"]
		"ammo":
			ok = p.weapons.add_ammo(item, amount)
			msg = "+%d %s" % [amount, WeaponSystem.AMMO_NAME[item]]
		"health":
			ok = p.heal(amount, 200.0 if item == "blackheart" else 100.0)
			msg = {"vial": "Vial of ichor", "heart": "A still-warm heart", "blackheart": "THE BLACK HEART BEATS IN YOU"}[item]
		"armor":
			ok = p.add_armor(amount, 200.0)
			msg = {"shard": "Bone shard", "ribcage": "OSSUARY MAIL", "plate": "REGENT'S SKULLPLATE"}[item]
		"frenzy":
			p.frenzy = 25.0
			ok = true
			msg = "SKULL OF WRATH — TRIPLE DAMAGE"
			Game.snd2d("bigroar", -4.0, 1.4)
			Game.hud.callout("GORE FRENZY", Color(1, 0.1, 0.0))
	if not ok:
		return
	Game.snd2d("heart_collect" if kind == "health" else ("weapon_pick_up" if kind == "weapon" else "pickup"), -6.0 if kind != "weapon" else 0.0)
	if kind != "weapon":
		Game.message(msg, Color(0.85, 0.75, 0.6), 2.0)
	if respawn > 0.0:
		_taken = true
		visible = false
		get_tree().create_timer(respawn).timeout.connect(func():
			_taken = false
			visible = true
			for body in get_overlapping_bodies():
				_on_body(body))
	else:
		queue_free()
