shader_type canvas_item;

uniform float blur_amount : hint_range(0.0, 5.0) = 2.2;
uniform vec4 tint : source_color = vec4(0.78, 0.80, 0.86, 1.0);

void fragment() {
	vec2 ps = TEXTURE_PIXEL_SIZE * blur_amount;
	vec4 col = texture(TEXTURE, UV) * 0.25;
	col += texture(TEXTURE, UV + vec2(ps.x, 0.0)) * 0.15;
	col += texture(TEXTURE, UV - vec2(ps.x, 0.0)) * 0.15;
	col += texture(TEXTURE, UV + vec2(0.0, ps.y)) * 0.15;
	col += texture(TEXTURE, UV - vec2(0.0, ps.y)) * 0.15;
	col += texture(TEXTURE, UV + ps) * 0.0375;
	col += texture(TEXTURE, UV - ps) * 0.0375;
	col += texture(TEXTURE, UV + vec2(ps.x, -ps.y)) * 0.0375;
	col += texture(TEXTURE, UV + vec2(-ps.x, ps.y)) * 0.0375;
	COLOR = col * tint;
}

//void light() {
//	// Called for every pixel for every light affecting the CanvasItem.
//	// Uncomment to replace the default light processing function with this one.
//}
