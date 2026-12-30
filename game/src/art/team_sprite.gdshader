shader_type canvas_item;
// Swaps the stand-in colours for this team's shirt and this player's skin and hair, and keeps pixels
// sharp at any window size: only the edges between art pixels are blended, and by less than one screen pixel.

instance uniform vec4 shirt : source_color = vec4(0.85, 0.31, 0.24, 1.0);
instance uniform vec4 skin : source_color = vec4(0.95, 0.75, 0.58, 1.0);
instance uniform vec4 hair : source_color = vec4(0.35, 0.22, 0.15, 1.0);
// 1 is all white, for the moment of a hit.
instance uniform float flash = 0.0;

vec3 tint(vec3 color, float v) {
	// Shadows lean towards blue instead of only getting darker.
	return mix(color * vec3(0.45, 0.38, 0.6), color, smoothstep(0.35, 1.0, v));
}

vec4 swap(vec4 c) {
	if (c.g < 0.02 && c.r > 0.4 && abs(c.r - c.b) < 0.02) {
		c.rgb = tint(shirt.rgb, c.r);
	} else if (c.r < 0.02 && c.g > 0.4 && abs(c.g - c.b) < 0.02) {
		c.rgb = tint(skin.rgb, c.g);
	} else if (c.b < 0.02 && c.r > 0.4 && abs(c.r - c.g) < 0.02) {
		c.rgb = tint(hair.rgb, c.r);
	}
	return vec4(c.rgb * c.a, c.a);
}

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE - 0.5;
	vec2 near = clamp((fract(p) - 0.5) / max(fwidth(p), vec2(0.0001)) + 0.5, 0.0, 1.0);
	ivec2 at = ivec2(floor(p));
	ivec2 end = textureSize(TEXTURE, 0) - 1;
	ivec2 a = clamp(at, ivec2(0), end);
	ivec2 b = clamp(at + 1, ivec2(0), end);
	vec4 top = mix(swap(texelFetch(TEXTURE, a, 0)), swap(texelFetch(TEXTURE, ivec2(b.x, a.y), 0)), near.x);
	vec4 bottom = mix(swap(texelFetch(TEXTURE, ivec2(a.x, b.y), 0)), swap(texelFetch(TEXTURE, b, 0)), near.x);
	vec4 c = mix(top, bottom, near.y);
	COLOR = vec4(mix(c.rgb / max(c.a, 0.001), vec3(1.0), flash), c.a);
}
