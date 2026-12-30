shader_type fog;
// Midnight / early-dawn street ground fog.
// Physically plausible settling mist: exponential height falloff from the pavement,
// soft corridor edges, slow wind-driven wisps; no fake emission — the volumetric fog is
// lit by real street lamps / shop lights / moon so lamp light diffuses through the mist.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float amount = 0.0;
uniform float density = 0.016;
uniform float height_falloff = 3.4;
uniform float ground_y = 0.0;
uniform vec2 center = vec2(0.0);
uniform vec2 half_size = vec2(10.0);
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform vec4 map_rect = vec4(-7950.0, -2912.5, 0.0000625, 0.0001);
uniform float drift = 0.0;
uniform vec2 wind = vec2(11.0, -7.0);
uniform vec3 fog_tint : source_color = vec3(0.62, 0.71, 0.88);
uniform float self_glow = 0.0;
uniform float moon_glow = 0.0;
uniform vec3 moon_tint : source_color = vec3(0.62, 0.74, 1.0);

void fog() {
	vec3 p = WORLD_POSITION;
	// Follow the actual terrain heightfield so fog hugs slopes and terraces across every town
	// (Lido hillside, Riva harbour, Borgo old town) instead of floating at a fixed local y.
	vec2 h_uv = (p.xz - map_rect.xy) * map_rect.zw;
	float base_y = ground_y;
	if (h_uv.x > 0.001 && h_uv.x < 0.999 && h_uv.y > 0.001 && h_uv.y < 0.999) {
		base_y = texture(height_tex, h_uv).r;
	}
	float h = max(p.y - base_y, 0.0);
	// exponential settling towards the pavement (denser low, thin above roofline/eye height)
	float settle = exp(-h / max(height_falloff, 0.05));
	float hug = exp(-h / max(height_falloff * 0.34, 0.05));
	// soft fade before the local FogVolume box boundary so no hard walls appear
	vec2 rel = abs((p.xz - center) / max(half_size, vec2(0.5)));
	float edge = 1.0 - smoothstep(0.72, 0.99, max(rel.x, rel.y));
	// slow advected wisps (pattern flows with wind, spatial anchor stays fixed)
	vec2 flow = wind * drift * 0.0015;
	vec2 uv = p.xz * 0.026 + flow + vec2(0.0, h * 0.022);
	float n1 = texture(noise_tex, uv).r;
	float n2 = texture(noise_tex, uv * 2.17 + vec2(0.37, 0.71) - flow * 0.55).r;
	float wisp = clamp(0.42 + 0.58 * (n1 * 0.62 + n2 * 0.38), 0.0, 1.0);
	float layers = settle * 0.60 + hug * 0.40;
	float dens = amount * density * layers * edge * (0.56 + 0.54 * wisp);
	DENSITY = max(dens, 0.0);
	ALBEDO = fog_tint;
	// Moonlight caught by the ground mist: cool blue scatter across the low fog layers,
	// stronger near the dense ground-hugging wisps; lets moonlight visibly light the fog.
	float moon_layer = (hug * 0.62 + settle * 0.38) * (0.45 + 0.55 * wisp);
	EMISSION = fog_tint * self_glow * amount * layers * edge
		+ moon_tint * moon_glow * amount * moon_layer * edge;
}
