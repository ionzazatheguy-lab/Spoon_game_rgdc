shader_type canvas_item;

uniform float maxLineWidth: hint_range(0.0, 100.0) = 24.0;
uniform float minLineWidth: hint_range(0.0, 100.0) = 8.0;
uniform float speed: hint_range(0.0, 10.0) = 1.0;
uniform float blockSize: hint_range(0.001, 100.0) = 20.0;
uniform vec4 color: source_color = vec4(1.0, 0.84, 0.0, 1.0);
uniform float tolerance: hint_range(0.0, 0.999) = 0.0;
uniform float outline_opacity: hint_range(0.0, 1.0) = 0.0;

// Set per frame by the script (harmless if you use separate images)
uniform vec2 region_pos = vec2(0.0);
uniform vec2 region_size = vec2(1.0);

bool border(vec2 uv) {
	vec2 uvBorder = abs(uv - vec2(0.5));
	return max(step(0.5, uvBorder.x), step(0.5, uvBorder.y)) > 0.0;
}

float get_alpha(sampler2D tex, vec2 uv) {
	if (border(uv)) return 0.0;
	return texture(tex, region_pos + uv * region_size).a;
}

float hash(vec2 p, float s) {
	return fract(35.1 * sin(dot(vec3(112.3, 459.2, 753.2), vec3(p, s))));
}

float noise(vec2 p, float s) {
	vec2 d = vec2(0, 1);
	vec2 b = floor(p);
	vec2 f = fract(p);
	return mix(
		mix(hash(b + d.xx, s), hash(b + d.yx, s), f.x),
		mix(hash(b + d.xy, s), hash(b + d.yy, s), f.x), f.y);
}

float get_line_width(vec2 p, float s) {
	p /= blockSize;
	float w = 0.0;
	float intensity = 1.0;
	for (int i = 0; i < 3; i++) {
		w = mix(w, noise(p, s), intensity);
		p /= 2.0;
		intensity /= 2.0;
	}
	return mix(maxLineWidth, minLineWidth, w);
}

// Samples rings out to the line width, so the outline is one solid band.
float in_range(vec2 size, sampler2D tex, vec2 uv) {
	float res = 0.0;
	for (int r = 1; r <= 4; r++) {
		float k = float(r) / 4.0;
		for (int a = 0; a < 16; a++) {
			float ang = float(a) * 0.392699; // 2*PI / 16
			res += get_alpha(tex, uv + vec2(cos(ang), sin(ang)) * size * k);
		}
	}
	return res;
}

void fragment() {
	vec4 modulate = COLOR;
	vec4 tex = texture(TEXTURE, UV);
	vec4 result = tex;

	if (tex.a <= tolerance && outline_opacity > 0.0) {
		vec2 px = TEXTURE_PIXEL_SIZE / region_size;
		vec2 luv = (UV - region_pos) / region_size;
		float timeStep = floor(TIME * speed);
		vec2 size = px * get_line_width(luv / px, timeStep);
		vec4 o = step(1.0 - tolerance, in_range(size, TEXTURE, luv)) * color;
		o.a *= outline_opacity;
		result = o;
	}
	COLOR = result * modulate;
}
