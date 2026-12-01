shader_type canvas_item;

uniform float speed : hint_range(0.1, 5.0) = 1.6;
uniform float frequency : hint_range(5.0, 120.0) = 100.0;
uniform float strength : hint_range(0.0, 0.02) = 0.0025;
uniform float shimmer_speed : hint_range(0.0, 5.0) = 1.2;
uniform float shimmer_amount : hint_range(0.0, 0.5) = 0.12;

void fragment() {
	vec2 uv = UV;

	// Dual overlapping sine waves for organic horizontal & vertical water ripples
	float wave_x = sin(uv.y * frequency + TIME * speed) * cos(uv.x * (frequency * 0.5) + TIME * (speed * 0.8));
	float wave_y = cos(uv.y * (frequency * 1.3) - TIME * (speed * 1.1));

	uv.x += wave_x * strength;
	uv.y += wave_y * (strength * 0.4);

	vec4 tex = texture(TEXTURE, uv);

	// Subtle brightness shimmer along the wave crests
	float shimmer = 1.0 + sin(uv.y * frequency * 0.8 + TIME * shimmer_speed) * shimmer_amount;
	tex.rgb *= shimmer;

	COLOR = tex;
}