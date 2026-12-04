// Onda de choque de la materia oscura (OBS-052, segundo bloque): un anillo que
// se abre desde el golpe y dobla lo que hay detras al pasar. `center` va en
// UV de la arena, `radius` y `width` en partes de su ancho; `aspect` es ancho
// entre alto. ArenaView.shockwave lo anima.
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform vec2 center = vec2(0.5);
uniform float radius = 0.0;
uniform float width = 0.08;
uniform float amount = 0.0;
uniform float aspect = 1.7778;

void fragment() {
	vec2 p = (UV - center) * vec2(aspect, 1.0);
	float d = length(p);
	float ring = smoothstep(width, 0.0, abs(d - radius));
	vec2 push = d > 0.0001 ? normalize(p) / vec2(aspect, 1.0) : vec2(0.0);
	vec3 behind = texture(screen_texture, SCREEN_UV - push * ring * amount).rgb;
	COLOR = vec4(behind + vec3(0.12, 0.06, 0.2) * ring * amount * 8.0, step(0.002, ring * amount));
}
