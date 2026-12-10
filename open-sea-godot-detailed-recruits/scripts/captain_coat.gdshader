shader_type canvas_item;
render_mode unshaded;

uniform vec4 coat_tint : source_color = vec4(1.0);

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	float blue_coat = smoothstep(0.015, 0.10, pixel.b - pixel.r);
	float brightness = dot(pixel.rgb, vec3(0.299, 0.587, 0.114));
	float dye_strength = (1.0 - min(min(coat_tint.r, coat_tint.g), coat_tint.b)) * 1.45;
	vec3 dyed = coat_tint.rgb * (0.17 + brightness * 1.02);
	COLOR = vec4(mix(pixel.rgb, dyed, blue_coat * clamp(dye_strength, 0.0, 1.0)), pixel.a);
}
