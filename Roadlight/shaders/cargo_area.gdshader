shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec2 cells = vec2(8.);
uniform vec3 mint : source_color = vec3(.41,1.,.83);

void fragment() {
	// Measure in tile units so the dots and the corner radii stay round.
	vec2 uv = UV*cells;
	vec2 q = abs(uv - cells*.5) - (cells*.5 - .41);
	float edge = abs(length(max(q,vec2(0.))) + min(max(q.x,q.y),0.) - .35);
	float dot_dist = length(fract(uv)-.5);
	float aa = max(.005, .5*length(fwidth(uv)));
	float d = min(edge-.031, dot_dist-.080);
	ALBEDO = mint;
	EMISSION = mint*.56;
	ALPHA = 1.-smoothstep(-aa,aa,d);
}
