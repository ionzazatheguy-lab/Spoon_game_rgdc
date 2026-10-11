shader_type canvas_item;

uniform vec4 tint_color : source_color = vec4(0.2, 0.6, 1.0, 1.0);
uniform float flash_intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
    vec4 tex_color = texture(TEXTURE, UV);
    // Blend original texture with a bright dash tint color based on intensity
    vec4 final_color = mix(tex_color, tint_color, flash_intensity);
    final_color.a = tex_color.a; // Keep original transparency shape
    COLOR = final_color;
}