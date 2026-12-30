shader_type canvas_item;
// Flow-following detail coordinates. RG stores a material label (in simulation UV units):
// it is advected backwards with the fog velocity so the fine fog texture moves with the
// fluid, then gently re-anchors to world UV to avoid unbounded shear/stretching.
uniform sampler2D detail_prev : filter_nearest, repeat_disable;
uniform sampler2D state_prev : filter_nearest, repeat_disable;
uniform vec2 sim_size = vec2(132.0, 236.0);
uniform float grid_w = 192.0;
uniform float grid_h = 320.0;
uniform float reset_flag = 0.0;
uniform float dt = 0.0;
uniform float detail_reset_tau = 14.0;

void fragment() {
	if (reset_flag > 0.5) {
		COLOR = vec4(UV, 0.0, 1.0);
	} else {
		vec2 ts = vec2(1.0 / grid_w, 1.0 / grid_h);
		vec2 v = texture(state_prev, UV).gb;
		vec2 back_uv = clamp(UV - v * dt / sim_size, ts * 0.5, 1.0 - ts * 0.5);
		vec2 label = texture(detail_prev, back_uv).rg;
		float rw = 1.0 - exp(-dt / max(detail_reset_tau, 0.5));
		label = mix(label, UV, rw);
		COLOR = vec4(label, 0.0, 1.0);
	}
}
