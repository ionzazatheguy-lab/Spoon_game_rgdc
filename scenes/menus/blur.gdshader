shader_type canvas_item;
// Blurs, desaturates and darkens whatever is behind it. Used by the pause menu.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur_amount : hint_range(0.0, 5.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float tint_strength : hint_range(0.0, 1.0) = 0.0;
uniform float saturation : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, blur_amount).rgb;
	float grey = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(grey), c, saturation);
	c = mix(c, tint.rgb, tint_strength);
	COLOR = vec4(c, 1.0);
}
