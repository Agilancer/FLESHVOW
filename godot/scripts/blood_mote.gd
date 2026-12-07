class_name BloodMote
extends MeshInstance3D
## A glowing bead of blood thrown out of a kill. It hangs for a beat, then homes in on the
## player and heals them on contact, so aggression keeps you alive.

const HEAL := 2.5

static var _mesh: QuadMesh

var vel := Vector3.ZERO
var _age := 0.0
var _speed := 0.0


static func burst(pos: Vector3, count: int) -> void:
	if _mesh == null:
		_mesh = QuadMesh.new()
		_mesh.size = Vector2(0.32, 0.32)
		var m := Gore.additive_mat(Gore.soft, Color(1.0, 0.14, 0.08), BaseMaterial3D.BILLBOARD_ENABLED)
		m.vertex_color_use_as_albedo = false
		_mesh.material = m
	for i in count:
		var b := BloodMote.new()
		b.mesh = _mesh
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Gore.root().add_child(b)
		b.global_position = pos
		b.vel = Vector3(randf_range(-1, 1), randf_range(0.6, 1.4), randf_range(-1, 1)).normalized() * randf_range(3.0, 6.0)


func _physics_process(delta: float) -> void:
	_age += delta
	var p := Game.player
	if p == null or _age > 7.0:
		queue_free()
		return
	scale = Vector3.ONE * (0.8 + 0.25 * sin(_age * 18.0))
	if _age < 0.4:
		vel = vel.lerp(Vector3.ZERO, minf(delta * 4.0, 1.0))
	else:
		var target := p.global_position + Vector3.UP * 1.1
		var to := target - global_position
		var d := to.length()
		_speed = minf(_speed + delta * 40.0, 26.0)
		vel = vel.lerp(to / maxf(d, 0.01) * _speed, minf(delta * 8.0, 1.0))
		if d < 0.9 and not p.dead:
			p.heal(HEAL, 100.0 if p.frenzy <= 0.0 else 150.0)
			Game.snd2d("pickup", -24.0, randf_range(1.6, 2.0))
			queue_free()
			return
	global_position += vel * delta
