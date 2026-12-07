class_name MuzzleFlash
extends Node3D
## An animated muzzle flash, drawn entirely by shaders (no sprite, so no square edges ever).
## Each shot: a jagged white-hot petal burst facing the eye plus three crossed flame tongues
## along the barrel. Over ~4-6 frames it blooms out, cools from white to the gun's colour to
## deep orange, and breaks up. Every shot gets a fresh seed, petal count and roll.

const FRONT_SHADER := """
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform float t = 1.0;
uniform float seed = 0.0;
uniform float petals = 5.0;
uniform float energy = 5.0;
uniform vec4 tint : source_color = vec4(1.0, 0.75, 0.4, 1.0);

float h1(float n) { return fract(sin(n) * 43758.5453); }
float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h1(i + seed * 17.0), h1(i + 1.0 + seed * 17.0), f);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float grow = smoothstep(-0.3, 0.2, t);
	float fade = 1.0 - smoothstep(0.35, 1.0, t);
	// petals: a few long spikes with ragged, noisy edges and uneven lengths
	float petal = pow(abs(cos(a * petals * 0.5 + seed * 6.2831)), 5.0);
	float pid = floor((a + 3.14159) / 6.28318 * petals + 0.5);
	float uneven = pow(n1(pid * 3.7 + seed * 9.0), 1.8);
	// one or two tongues reach much further than the rest
	if (abs(pid - floor(fract(seed * 0.37) * petals)) < 0.5 || abs(pid - floor(fract(seed * 0.71) * petals)) < 0.5) { uneven = 1.35; }
	float jag = n1(a * 11.0 + seed * 23.0);
	float reach = mix(0.16, 0.98, petal * (0.3 + 0.7 * min(uneven, 1.35))) * (0.75 + 0.25 * jag) * grow;
	float shape = smoothstep(reach, reach * 0.3, r);
	// the core: a hot round bloom that collapses as the flash cools
	float core = exp(-r * r * mix(22.0, 50.0, t));
	float m = (shape * 0.85 + core * 1.8) * fade;
	vec3 hot = vec3(1.0, 0.96, 0.86);
	vec3 deep = tint.rgb * vec3(1.0, 0.5, 0.25);
	vec3 col = mix(deep, tint.rgb, smoothstep(1.0, 0.25, r / (reach + 0.001)));
	col = mix(col, hot, clamp(core * (1.2 - t * 1.4), 0.0, 1.0));
	ALBEDO = col * m * energy * smoothstep(1.0, 0.82, r);
	ALPHA = 0.0;  // premultiplied with zero coverage = pure additive light, and leaves alpha untouched
}
"""

const SIDE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform float t = 1.0;
uniform float seed = 0.0;
uniform float energy = 4.0;
uniform vec4 tint : source_color = vec4(1.0, 0.75, 0.4, 1.0);

float h1(float n) { return fract(sin(n) * 43758.5453); }
float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h1(i + seed * 31.0), h1(i + 1.0 + seed * 31.0), f);
}

void fragment() {
	float y = 1.0 - UV.y;          // 0 at the muzzle, 1 at the tip
	float x = abs(UV.x * 2.0 - 1.0);
	float len = mix(0.35, 1.0, smoothstep(0.0, 0.3, t));
	float yy = y / len;
	float tip = smoothstep(1.0, 0.7, yy);
	// a tongue: pinched at the muzzle, fat in the middle, ragged licks travelling outward
	float lick = n1(yy * 6.0 - t * 14.0) * 0.55 + n1(yy * 15.0 - t * 26.0 + 4.0) * 0.45;
	float w = (0.2 + 0.8 * sin(clamp(yy, 0.0, 1.0) * 3.0)) * (0.45 + 0.55 * lick);
	float body = smoothstep(w, w * 0.25, x);
	float fade = 1.0 - smoothstep(0.3, 1.0, t);
	vec3 col = mix(vec3(1.0, 0.95, 0.82), tint.rgb, smoothstep(0.0, 0.45, yy));
	col = mix(col, tint.rgb * vec3(0.85, 0.4, 0.18), smoothstep(0.45, 1.0, yy));
	ALBEDO = col * body * tip * fade * energy * smoothstep(0.0, 0.06, y);
	ALPHA = 0.0;
}
"""

static var _front_sh: Shader
static var _side_sh: Shader

var duration := 0.07
var _t := 1.0
var _front: MeshInstance3D
var _sides: Array[MeshInstance3D] = []
var _front_mat: ShaderMaterial
var _side_mat: ShaderMaterial


func _init() -> void:
	if _front_sh == null:
		_front_sh = Shader.new()
		_front_sh.code = FRONT_SHADER
		_side_sh = Shader.new()
		_side_sh.code = SIDE_SHADER
	_front_mat = ShaderMaterial.new()
	_front_mat.shader = _front_sh
	_side_mat = ShaderMaterial.new()
	_side_mat.shader = _side_sh
	_front = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_front.mesh = q
	_front.material_override = _front_mat
	add_child(_front)
	var sq := QuadMesh.new()
	sq.size = Vector2.ONE
	for k in 3:
		var m := MeshInstance3D.new()
		m.mesh = sq
		m.material_override = _side_mat
		add_child(m)
		_sides.append(m)
	for m: MeshInstance3D in [_front] + _sides:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 1.0
	visible = false


func set_layers(mask: int) -> void:
	_front.layers = mask
	for m in _sides:
		m.layers = mask


## Fire at a world position. basis: -Z along the barrel, +Z back toward the eye.
func fire(pos: Vector3, basis: Basis, tint: Color, size: float, flame_len: float, dur := 0.07) -> void:
	var seed := randf() * 100.0
	var roll := randf() * TAU
	global_transform = Transform3D(basis.orthonormalized() * Basis(Vector3.BACK, roll), pos)
	duration = dur
	_t = 0.12
	var fs := 0.18 * size * randf_range(0.85, 1.2)
	_front.scale = Vector3(fs * randf_range(0.9, 1.25), fs * randf_range(0.7, 0.95), 1.0)
	_front.position = Vector3(0, 0, -0.01)
	_front_mat.set_shader_parameter("seed", seed)
	_front_mat.set_shader_parameter("petals", float([4, 5, 5, 6, 7].pick_random()))
	_front_mat.set_shader_parameter("tint", tint)
	_front_mat.set_shader_parameter("energy", 4.5 + size * 1.5)
	_side_mat.set_shader_parameter("seed", seed)
	_side_mat.set_shader_parameter("tint", tint)
	_side_mat.set_shader_parameter("energy", 3.5 + size)
	var length := flame_len * 0.6 * size * randf_range(0.8, 1.2)
	var width := 0.075 * size
	for k in _sides.size():
		var r := k * PI / 3.0 + randf_range(-0.25, 0.25)
		var b := Basis(Vector3.BACK, r) * Basis(Vector3.RIGHT, -PI * 0.5)
		_sides[k].transform = Transform3D(b * Basis.from_scale(Vector3(width * randf_range(0.8, 1.25), length, 1.0)), Vector3(0, 0, -length * 0.5))
	_set_t(_t)
	visible = true


func _set_t(v: float) -> void:
	_front_mat.set_shader_parameter("t", v)
	_side_mat.set_shader_parameter("t", v)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta / maxf(duration, 0.01)
	if _t >= 1.0:
		visible = false
		return
	_set_t(_t)
