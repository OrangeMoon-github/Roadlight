shader_type fog;
uniform float strength = 1.;
uniform float drift = 0.;

void fog() {
    // Moving low banks on the lake and under tree canopies. Keep the
    // centreline clear so the effect never fills the cab or hides cargo.
    vec3 p = WORLD_POSITION;
    float verge = smoothstep(4.6, 11., abs(p.x));
    float lake = 1. - smoothstep(-22., -10., p.x);
    vec2 q = p.xz + vec2(drift, drift * .31);
    float ripple = sin(q.x*.22 + sin(q.y*.12)) * cos(q.y*.29 - q.x*.08);
    float bank = .5 + .32*sin(q.y*.123 + q.x*.071) + .18*ripple;
    float base = mix(.35, -2.35, lake);
    float falloff = 1. - smoothstep(.0, mix(3.1, 1.95, lake) + bank*2., p.y-base);
    float low = smoothstep(base-1.4, base, p.y);
    DENSITY = strength * verge * low * falloff * (.004 + .030*bank*bank + lake*.009);
    ALBEDO = vec3(.87, .94, 1.);
}
