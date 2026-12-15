shader_type canvas_item;

uniform sampler2D motion_vectors : filter_linear, repeat_disable;
uniform sampler2D character_atlas : source_color, filter_linear, repeat_disable;
uniform vec2 source_cell = vec2(0.0);
uniform vec2 target_cell = vec2(1.0, 0.0);
uniform float phase : hint_range(0.0, 1.0) = 0.0;
uniform float flash_amount = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float tint_amount = 0.0;
uniform vec4 tint_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);
varying vec4 item_modulate;

void vertex() {
	item_modulate = COLOR;
}

vec4 motion_at(vec2 point) {
	return texture(motion_vectors, (source_cell + clamp(point, vec2(0.5 / 181.0), vec2(180.5 / 181.0))) / vec2(4.0, 3.0));
}

vec4 pose_at(vec2 point, vec2 cell) {
	if (any(lessThan(point, vec2(0.0))) || any(greaterThan(point, vec2(1.0)))) {
		return vec4(0.0);
	}
	return texture(character_atlas, (cell + clamp(point, vec2(0.5 / 362.0), vec2(361.5 / 362.0))) / vec2(4.0, 3.0));
}

void fragment() {
	vec2 local = UV * vec2(4.0, 3.0) - source_cell;
	vec2 a = local;
	vec2 b = local;
	// Inverse motion mapping brings corresponding features to the same location.
	for (int i = 0; i < 3; i++) {
		a = local - phase * motion_at(a).xy;
		b = local - (1.0 - phase) * motion_at(b).zw;
	}
	vec4 first = pose_at(a, source_cell);
	vec4 second = pose_at(b, target_cell);
	// Premultiplied blend prevents dark outlines around transparent flame/armor.
	float alpha = mix(first.a, second.a, phase);
	vec3 rgb = mix(first.rgb * first.a, second.rgb * second.a, phase) / max(alpha, 0.00001);
	rgb = mix(rgb, tint_color.rgb, tint_amount);
	rgb = mix(rgb, flash_color.rgb, flash_amount);
	COLOR = vec4(rgb, alpha) * item_modulate;
}
