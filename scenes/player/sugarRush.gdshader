shader_type canvas_item;

uniform float rainbow_speed = 2.5;
uniform float rainbow_strength = 0.8;

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    float hue = fract(TIME * rainbow_speed + UV.x * 0.35);

    vec3 rainbow = vec3(
        0.5 + 0.5 * cos(6.28318 * hue),
        0.5 + 0.5 * cos(6.28318 * (hue - 0.333)),
        0.5 + 0.5 * cos(6.28318 * (hue - 0.667))
    );

    COLOR = vec4(
        mix(tex.rgb, rainbow, rainbow_strength),
        tex.a
    );
}