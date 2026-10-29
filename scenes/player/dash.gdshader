shader_type canvas_item;

// Dash: the spoon is tinted with tint_color.
uniform vec4 tint_color : source_color = vec4(0.2, 0.6, 1.0, 1.0);
uniform float flash_intensity : hint_range(0.0, 1.0) = 0.0;

// Parry: the spoon flashes pure white (kept separate so a dash and a parry can't fight over one value).
uniform float parry_flash : hint_range(0.0, 1.0) = 0.0;

// Sugar Rush: rainbow colours.
uniform float rainbow_hue : hint_range(0.0, 1.0) = 0.0;
uniform float rainbow_strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec4 modulate = COLOR;   // the node's modulate / self_modulate. Keep it, or fades and tints stop working.

	vec3 col = mix(tex.rgb, tint_color.rgb, flash_intensity);
	col = mix(col, vec3(1.0), parry_flash);

	// Rainbow that keeps the spoon's own light and dark areas.
	// (Mixing straight to the rainbow colour turned the whole spoon into a flat silhouette.)
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 rainbow = 0.5 + 0.5 * cos(6.28318 * (rainbow_hue + vec3(0.0, 0.66667, 0.33333)));
	vec3 rainbow_lit = clamp(rainbow * (0.55 + lum * 0.8), 0.0, 1.0);
	col = mix(col, rainbow_lit, rainbow_strength * 0.85);

	COLOR = vec4(col * modulate.rgb, tex.a * modulate.a);
}
