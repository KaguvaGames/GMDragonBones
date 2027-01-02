// One puff of fire, drawn many times with added light. The colour of the vertex says: red how old it is (0 to 1), green which one it is, blue nothing.
#ifdef GL_ES
precision highp float; // phones start with half precision, which ends at 65504
#endif
varying vec2 v_uv;
varying vec2 v_place;
varying vec4 v_colour;

uniform vec3 u_hot;       // the colour in the middle of its life
uniform vec3 u_cold;      // and at its end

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

void main()
{
    float age = v_colour.r;
    vec2 p = v_uv * 2.0 - 1.0;
    float shift = v_colour.g * 91.0;
    // tongues of flame: the noise is folded, so it has sharp bright edges and dark gaps
    vec2 bend = vec2(noise(p * 1.7 + shift), noise(p * 1.7 - shift)) - 0.5;
    float a1 = 1.0 - abs(noise(p * 2.1 + bend * 2.4 + shift) * 2.0 - 1.0);
    float a2 = 1.0 - abs(noise(p * 4.7 + bend * 3.6 - shift) * 2.0 - 1.0);
    float n = a1 * 0.65 + a2 * 0.35;
    float r = length(p + bend * 0.7);
    float body = smoothstep(0.92, 0.10, r);
    float torn = smoothstep(0.25 + age * 0.62, 0.62 + age * 0.40, n + body * 0.45 * (1.0 - age));
    float a = body * torn;
    float heat = clamp(body * n * 1.5 - age * 0.95, 0.0, 1.0);
    vec3 c = mix(u_cold, u_hot, smoothstep(0.0, 0.35, heat + 0.12));
    c = mix(c, vec3(1.0, 0.90, 0.62), smoothstep(0.50, 0.95, heat));
    gl_FragColor = vec4(c * a * (1.0 - age * age) * v_colour.a, 1.0);
}
