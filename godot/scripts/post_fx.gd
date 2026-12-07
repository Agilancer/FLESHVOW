class_name PostFx
extends CanvasLayer
## Full-screen finishing pass over the world and the gun (below the HUD): lens edge fringing,
## a light unsharp mask for crisp textures, a soft vignette and moving film grain.
## Works on the Compatibility renderer (WebGL2) as well as desktop.

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.32;
uniform float grain = 0.035;
uniform float fringe = 0.0012;
uniform float sharpen = 0.3;
uniform float lift = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float d = length(c * vec2(1.0, 0.8));
	vec2 off = c * fringe * smoothstep(0.34, 0.62, d) * 4.0;
	vec3 col;
	col.r = texture(screen, uv + off).r;
	col.g = texture(screen, uv).g;
	col.b = texture(screen, uv - off).b;
	if (sharpen > 0.0) {
		vec2 px = SCREEN_PIXEL_SIZE;
		vec3 blur = (texture(screen, uv + vec2(px.x, 0.0)).rgb + texture(screen, uv - vec2(px.x, 0.0)).rgb
			+ texture(screen, uv + vec2(0.0, px.y)).rgb + texture(screen, uv - vec2(0.0, px.y)).rgb) * 0.25;
		col += (col - blur) * sharpen;
	}
	float v = smoothstep(0.78, 0.22, d);
	col *= mix(1.0 - vignette, 1.0, v);
	// lift the very blacks a touch so shadow detail never crushes to pure black
	col = col * (1.0 - lift) + lift * vec3(0.9, 0.85, 0.8);
	float n = fract(sin(dot(floor(FRAGCOORD.xy) + fract(TIME * 7.13) * 113.0, vec2(12.9898, 78.233))) * 43758.5453);
	col += (n - 0.5) * grain;
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
"""

var _mat: ShaderMaterial


func _ready() -> void:
	layer = 1
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	if Game.mobile:
		# phones: keep the cheap parts
		_mat.set_shader_parameter("sharpen", 0.0)
		_mat.set_shader_parameter("fringe", 0.0)
	rect.material = _mat
	add_child(rect)
