extends Node
## Prints boss and enemy dimensions in world space (run with `-- --probe`).


func _ready() -> void:
	await get_tree().create_timer(0.5).timeout
	var G := get_tree().root.get_node("Game")
	var b: BossHydra = G.level.boss
	G.player.global_position = Vector3(66, 40.1, -150)
	b.activate()
	await get_tree().create_timer(6.0).timeout
	print("boss pos ", b.global_position, " state ", b.state, " visible ", b.visible, " model vis ", b.model.visible)
	print("skel scale ", b.skel.global_transform.basis.get_scale())
	var aabb := AABB()
	var first := true
	for mi: MeshInstance3D in b.model.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = mi.global_transform * mi.get_aabb()
		print("  mesh ", mi.name, " vis=", mi.visible, " aabb=", a)
		aabb = a if first else aabb.merge(a)
		first = false
	print("boss aabb ", aabb)
	for h in ["l", "m", "r"]:
		print(" head ", h, " at ", b._bone_pos(b.heads[h]["head_bone"]))
	print(" chest at ", b._bone_pos(b.skel.find_bone("chest")))
	print(" anim ", b.ap.current_animation, " playing ", b.ap.is_playing())
	get_tree().quit()
