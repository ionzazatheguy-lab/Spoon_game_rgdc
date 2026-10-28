
shader_type canvas_item;

uniform vec4 tint_color : source_color = vec4(0.2, 0.6, 1.0, 1.0);
uniform float flash_intensity : hint_range(0.0, 1.0) = 0.0;

uniform float rainbow_hue : hint_range(0.0, 1.0) = 0.0;
uniform float rainbow_strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
    vec4 tex_color = texture(TEXTURE, UV);

    // Existing dash/parry flash effect.
    vec3 base_color = mix(
        tex_color.rgb,
        tint_color.rgb,
        flash_intensity
    );

    // Continuously changing rainbow color.
    vec3 rainbow = 0.5 + 0.5 * cos(
        6.28318 * (rainbow_hue + vec3(0.0, 0.66667, 0.33333))
    );

    // Blend rainbow over the spoon while Sugar Rush is active.
    vec3 final_color = mix(
        base_color,
        rainbow,
        rainbow_strength
    );

    COLOR = vec4(final_color, tex_color.a);
}
