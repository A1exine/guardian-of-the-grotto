shader_type canvas_item;

uniform vec4 glow_color : source_color = vec4(0.0, 0.85, 1.0, 1.0);
uniform float glow_radius : hint_range(0.0, 50.0) = 15.0;
uniform float glow_intensity : hint_range(0.0, 5.0) = 1.5;

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    vec2 ps = TEXTURE_PIXEL_SIZE;
    float alpha_sum = 0.0;
    
    // Sample in 16 directions and 3 distance rings for a smooth, wide blur
    int directions = 16;
    int rings = 3;
    
    for (int d = 0; d < directions; d++) {
        float angle = float(d) * 6.2831853 / float(directions);
        vec2 dir = vec2(cos(angle), sin(angle));
        
        for (int r = 1; r <= rings; r++) {
            float dist = glow_radius * (float(r) / float(rings));
            alpha_sum += texture(TEXTURE, UV + dir * ps * dist).a;
        }
    }
    
    float blur_alpha = alpha_sum / float(directions * rings);
    vec4 glow = vec4(glow_color.rgb, blur_alpha * glow_color.a * glow_intensity);
    
    // Blend the original progress bar crisp on top of the soft glow
    COLOR = mix(glow, tex, tex.a);
}
