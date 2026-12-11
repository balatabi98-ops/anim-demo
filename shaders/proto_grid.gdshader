// LocoDev / прототип стиліндегі торлы материал. Әлемдік координатпен салынады,
// сондықтан кез келген өлшемдегі қорапта тор 1 метр болып қалады.
// World-space prototype grid: 1 m major lines, 0.25 m minor lines on any box size.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.52, 0.53, 0.55);
uniform vec3 line_color : source_color = vec3(0.30, 0.31, 0.33);
uniform float major_size = 1.0;
uniform float minor_size = 0.25;
uniform float major_width = 0.018;
uniform float minor_width = 0.006;
uniform float roughness_value = 0.85;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float grid_line(vec2 p, float cell, float half_width) {
	vec2 d = abs(fract(p / cell - 0.5) - 0.5) * cell;
	vec2 aa = fwidth(p) * 0.75;
	vec2 l = 1.0 - smoothstep(vec2(half_width) - aa, vec2(half_width) + aa, d);
	return max(l.x, l.y);
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 uv;
	if (n.y >= n.x && n.y >= n.z) {
		uv = world_pos.xz;
	} else if (n.x >= n.z) {
		uv = world_pos.zy;
	} else {
		uv = world_pos.xy;
	}
	float major = grid_line(uv, major_size, major_width);
	float minor = grid_line(uv, minor_size, minor_width) * 0.45;
	ALBEDO = mix(base_color, line_color, max(major, minor));
	ROUGHNESS = roughness_value;
	SPECULAR = 0.3;
}
