shader_type canvas_item;

uniform float waterline;
uniform float roll;
uniform float ripple_time;
varying vec2 hull_point;

void vertex() {
	hull_point = VERTEX;
}

void fragment() {
	vec4 hull = texture(TEXTURE, UV);
	vec2 down = vec2(sin(roll), cos(roll));
	float along = dot(hull_point, vec2(down.y, -down.x));
	float chop = 1.8 * sin(along * 0.070 + ripple_time * 2.2)
		+ 1.1 * sin(along * 0.143 - ripple_time * 1.8);
	float depth = dot(hull_point, down) - waterline - chop;
	float surface = smoothstep(-0.8, 1.2, depth);
	float scatter = smoothstep(1.5, 31.0, depth);
	float light = dot(hull.rgb, vec3(0.299, 0.587, 0.114));
	vec3 submerged = mix(vec3(0.023, 0.096, 0.151), vec3(0.056, 0.316, 0.380), light);
	vec3 color = mix(hull.rgb, submerged, surface);
	float glint = (1.0 - smoothstep(0.5, 2.4, abs(depth)));
	float broken_crest = smoothstep(0.09, 0.8, sin(along * 0.151 + ripple_time * 1.6));
	color = mix(color, vec3(0.37, 0.79, 0.75), glint * (0.14 + 0.50 * broken_crest));
	COLOR = vec4(color, hull.a * mix(1.0, 0.65 * (1.0 - scatter), surface));
}
