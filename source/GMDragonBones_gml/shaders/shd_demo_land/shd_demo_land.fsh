// One row of hills with a forest on it, seen against the light, with mist in the valleys.
#ifdef GL_ES
precision highp float; // phones start with half precision, which ends at 65504
#endif
varying vec2 v_uv;
varying vec2 v_place;
varying vec4 v_colour;

uniform float u_time;
uniform vec4 u_row;       // how far it has moved, height of the ground, size of the trees, how near it is (0 to 1)
uniform vec3 u_tint;      // the light near the horizon
uniform vec4 u_glow;      // a light in the forest: x, y, reach, strength
uniform vec3 u_glow_tint;

float hash(vec2 p)
{
    vec2 q = fract(p * vec2(0.1031, 0.1030));
    q += dot(q, q.yx + 33.33);
    return fract((q.x + q.y) * q.x);
}

float noise(vec2 p)
{
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float ground(float x)
{
    return u_row.y - 95.0 * u_row.z * noise(vec2(x * 0.0026 / u_row.z + 7.0, u_row.w * 40.0)) - 22.0 * u_row.z * noise(vec2(x * 0.012 / u_row.z, 3.0));
}

// a fir: branches in steps, wider to the foot. Above 0 inside
float fir(vec2 p, float cell, float wide)
{
    float r = hash(vec2(cell, u_row.w * 60.0 + 2.0));
    float x = (cell + 0.5 + (r - 0.5) * 0.6) * wide;
    float tall = wide * (1.7 + 2.3 * hash(vec2(cell, u_row.w * 60.0 + 9.0)));
    float foot = ground(x) + 10.0 * u_row.z;
    float h = (p.y - (foot - tall)) / tall;
    float saw = fract(h * 6.0);
    float half_wide = tall * 0.27 * h * (0.58 + 0.42 * saw);
    return h < 0.0 ? -1.0 : half_wide - abs(p.x - x);
}

void main()
{
    vec2 p = vec2(v_place.x + u_row.x, v_place.y);
    float wide = 34.0 * u_row.z;
    float cell = floor(p.x / wide);
    float d = p.y - ground(p.x);
    for (int i = -2; i <= 2; i++) d = max(d, fir(p, cell + float(i), wide));
    float a = smoothstep(-0.6, 0.9, d);
    if (a < 0.01) discard;
    float down = p.y - ground(p.x);
    vec3 c = mix(u_tint * 0.17 + vec3(0.055, 0.025, 0.075), vec3(0.020, 0.012, 0.032), u_row.w);
    c += u_tint * 0.16 * (1.0 - u_row.w * 0.6) * exp(-max(0.0, d) * 0.22);
    float mist = noise(vec2(p.x * 0.004 + u_time * 0.08, p.y * 0.013)) * 0.6 + noise(vec2(p.x * 0.011 - u_time * 0.05, p.y * 0.03)) * 0.4;
    c = mix(c, u_tint * 0.30 + vec3(0.10, 0.05, 0.12), smoothstep(-20.0, 120.0, down) * mist * 0.75 * (1.0 - 0.5 * u_row.w));
    vec2 g = v_place - u_glow.xy;
    c += u_glow_tint * u_glow.w * 0.30 / (1.0 + dot(g, g) / (u_glow.z * u_glow.z)) * (0.4 + 0.6 * exp(-max(0.0, d) * 0.12));
    gl_FragColor = vec4(c, a) * v_colour;
}
