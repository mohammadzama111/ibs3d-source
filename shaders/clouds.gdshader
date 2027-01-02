// Day-sky clouds for the CloudDome hemisphere (parent, 2 Jan).
// The first attempt put a 256x128 noise texture on the dome and the sphere's UVs stretched it into
// vertical white bars. This samples the noise in WORLD XZ instead, so a cloud is a shape on the
// ground plane lifted into the sky: no stretching, and it scrolls past as the bike moves.
// Cost rule from the parent: per-pixel on a 3 GB phone, so three unrolled octaves, no loop, no
// texture fetch. If the gameplay FPS drops, the octave count is the first thing to cut.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform vec4 cloud_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 haze_color : source_color = vec4(0.86, 0.90, 0.95, 1.0);
uniform float cover : hint_range(0.0, 1.0) = 0.5;
uniform float cloud_scale = 0.0016;
uniform float drift = 0.004;
uniform float opacity : hint_range(0.0, 1.0) = 0.9;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz * cloud_scale + vec2(TIME * drift, TIME * drift * 0.35);
	// three octaves, unrolled
	float n = 0.5 * vnoise(p);
	n += 0.25 * vnoise(p * 2.03 + vec2(11.3, 7.7));
	n += 0.125 * vnoise(p * 4.11 + vec2(3.1, 19.4));
	n /= 0.875;
	float c = smoothstep(1.0 - cover, 1.0 - cover + 0.26, n);
	// the dome is 900 m: h is 0 at the horizon ring and 1 at the zenith
	float h = clamp((world_pos.y - MODEL_MATRIX[3].y) / 900.0, 0.0, 1.0);
	c *= smoothstep(0.012, 0.12, h);
	// horizon haze: a pale band in the lowest part of the dome, over and above the cloud alpha
	float haze = (1.0 - smoothstep(0.0, 0.16, h)) * 0.55;
	ALBEDO = mix(cloud_color.rgb, haze_color.rgb, clamp(haze * 1.6, 0.0, 1.0));
	ALPHA = clamp(max(c * opacity, haze), 0.0, 1.0);
}
