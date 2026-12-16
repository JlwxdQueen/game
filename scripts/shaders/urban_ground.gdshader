shader_type spatial;
render_mode specular_disabled;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap, repeat_enable;
uniform bool slabs = false;
uniform vec4 tint : source_color = vec4(1.0);
varying vec3 world_position;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 wp = world_position.xz;
	vec3 base;
	if (slabs) {
		vec2 cell = floor(wp / 1.35);
		vec2 local = fract(wp / 1.35);
		float r = hash(cell);
		vec2 uv = local;
		if(r < 0.25) { uv = vec2(local.y, 1.0-local.x); }
		else if(r < 0.5) { uv = 1.0-local; }
		else if(r < 0.75) { uv = vec2(1.0-local.y, local.x); }
		base = texture(albedo_map, uv * 0.7 + vec2(hash(cell+4.0),hash(cell+7.0))*0.3).rgb;
		float seam = min(min(local.x,1.0-local.x), min(local.y,1.0-local.y));
		base *= mix(0.66, 1.0, smoothstep(0.0,0.015,seam)) * mix(0.91,1.07,r);
	} else {
		vec3 fine = texture(albedo_map, wp * 0.35).rgb;
		vec3 broad = texture(albedo_map, wp * 0.043 + vec2(0.37,0.19)).rgb;
		base = fine * 0.68 + broad * 0.32;
	}
	ALBEDO = base * tint.rgb;
	ROUGHNESS = 0.96;
}
