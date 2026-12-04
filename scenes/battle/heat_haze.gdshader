// La calima de un golpe de calor (OBS-052, segundo bloque): ondula lo que hay
// detras dentro de un circulo que se apaga en los bordes, y lo tine un poco
// de naranja. `strength` va de 0 a 1 y la apaga ElementBurst.
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 0.0;
uniform float phase = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float mask = smoothstep(1.0, 0.25, length(p)) * strength;
	vec2 wobble = vec2(sin(p.y * 16.0 + phase), cos(p.x * 12.0 + phase * 1.4)) * 0.007 * mask;
	vec3 behind = texture(screen_texture, SCREEN_UV + wobble).rgb;
	COLOR = vec4(behind + vec3(0.09, 0.035, 0.0) * mask, step(0.002, mask));
}
