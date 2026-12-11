shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 motion[11];
uniform vec4 core_tint : source_color = vec4(0.26, 0.41, 0.20, 1.0);
uniform vec4 tip_tint : source_color = vec4(0.58, 0.74, 0.33, 1.0);
varying vec3 vine_tint;
varying float luminous;

vec3 safe_axis(vec3 axis, vec3 fallback) {
	return length(axis) > 0.00001 ? normalize(axis) : fallback;
}

vec3 arc_point(float progress) {
	vec3 start = motion[0].xyz;
	vec3 stop = motion[1].xyz;
	vec3 axis = stop - start;
	float age = motion[4].w;
	float fraction = mix(motion[10].x, motion[10].y, progress);
	float envelope = sin(fraction * PI);
	float beat = fraction * TAU * motion[10].w - age * 22.0;
	float ripple = motion[10].z * envelope * smoothstep(0.0, 1.5, length(axis));
	vec3 arch = mix(start, stop, fraction);
	arch.y += envelope * motion[0].w + cos(beat) * ripple * motion[8].w;
	return arch + safe_axis(cross(axis, vec3(0.0, 1.0, 0.0)), vec3(1.0, 0.0, 0.0)) * sin(beat) * ripple;
}

vec3 coil_point(float progress) {
	float t = progress * motion[2].w;
	float angle = motion[6].w + t * TAU * 2.05;
	float radius = mix(0.47, 0.34, t) * mix(1.05, 0.86, motion[5].w);
	vec3 center = mix(motion[2].xyz, motion[3].xyz, t);
	vec3 side = mix(motion[4].xyz, motion[6].xyz, t);
	vec3 back = mix(motion[5].xyz, motion[7].xyz, t);
	vec3 point = center + side * (cos(angle) * radius) + back * (sin(angle) * radius * 0.78);
	return mix(motion[9].xyz, point, motion[1].w);
}

vec3 path_point(float progress, bool coil) {
	vec3 route = coil ? coil_point(progress) : arc_point(progress);
	return mix(route, motion[8].xyz, motion[3].w);
}

void vertex() {
	float p = UV.x;
	bool coil = UV.y > 0.5;
	bool coiling = motion[9].w > 0.5;
	float sample_point = coil && !coiling ? 1.0 : p;
	bool sample_coil = coil && coiling;
	vec3 at = path_point(sample_point, sample_coil);
	vec3 before = path_point(max(0.0, sample_point - 0.010), sample_coil);
	vec3 after = path_point(min(1.0, sample_point + 0.010), sample_coil);
	// Share the frame at the flight-to-coil seam to avoid a pinched junction.
	if (coiling && !coil && p >= 0.999) {
		after = path_point(0.010, true);
	} else if (coiling && coil && p <= 0.011) {
		before = path_point(0.990, false);
	}
	vec3 tangent = safe_axis(after - before, vec3(0.0, 0.0, 1.0));
	vec3 right = safe_axis(cross(tangent, vec3(0.0, 1.0, 0.0)), vec3(1.0, 0.0, 0.0));
	vec3 top = normalize(cross(right, tangent));
	NORMAL = normalize(right * VERTEX.x + top * VERTEX.y);
	float tone = coiling ? (coil ? mix(0.36, 1.0, p) : p * 0.36) : sample_point;
	float rib = 0.94 + 0.08 * sin(tone * 35.0 - motion[4].w * 7.0);
	float tip = mix(0.94, 0.43, tone);
	float radius = motion[7].w * tip * rib;
	VERTEX = at + NORMAL * radius;
	vine_tint = mix(core_tint.rgb, tip_tint.rgb, tone * 0.8 + 0.16) * COLOR.r;
	luminous = 0.14 + 0.11 * pow(tone, 4.0);
}

void fragment() {
	float contour = 0.69 + 0.29 * max(0.0, dot(normalize(NORMAL), normalize(vec3(0.36, 0.62, 0.69))));
	ALBEDO = vine_tint * (contour + luminous);
}
