// Dusk: a huge low moon, long burning clouds, mountains and a castle far away. Lightning now and then.
#ifdef GL_ES
precision highp float; // phones start with half precision, which ends at 65504
#endif
varying vec2 v_uv;
varying vec2 v_place;
varying vec4 v_colour;

uniform float u_time;
uniform vec4 u_moon;      // x, y, radius, lightning 0 to 1
uniform vec3 u_tint;      // the colour of the light near the horizon
uniform float u_scroll;   // how far the viewer has moved to the right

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
    float a = mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x);
    float b = mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x);
    return mix(a, b, f.y);
}

float cloud(vec2 p)
{
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 5; i++)
    {
        v += a * noise(p);
        p = p * 2.03 + vec2(17.0, 9.0);
        a *= 0.5;
    }
    return v;
}

float tower(vec2 p, float x, float top, float w)
{
    float d = abs(p.x - x);
    float body = step(d, w) * step(top, p.y);
    float crown = step(d, w * 1.25) * step(top - 4.0, p.y) * step(p.y, top + 7.0);
    float roof = step(d, (p.y - top + w * 3.4) * 0.38) * step(p.y, top);
    return max(max(body, crown), roof);
}

void main()
{
    vec2 p = v_place;
    float h = clamp((640.0 - p.y) / 760.0, 0.0, 1.0);
    vec3 c = mix(u_tint * vec3(1.0, 0.50, 0.32), vec3(0.24, 0.08, 0.20), smoothstep(0.0, 0.45, h));
    c = mix(c, vec3(0.045, 0.035, 0.12), smoothstep(0.30, 1.0, h));
    vec2 cell = floor(p / 12.0);
    vec2 at = fract(p / 12.0) - vec2(0.5) - (vec2(hash(cell + 3.1), hash(cell + 8.7)) - 0.5) * 0.7;
    c += vec3(1.0, 0.86, 0.8) * step(0.92, hash(cell)) * smoothstep(0.12, 0.02, length(at)) * smoothstep(0.45, 0.9, h) * (0.5 + 0.5 * sin(u_time * 2.0 + hash(cell + 5.0) * 40.0));
    vec2 m = p - u_moon.xy;
    float d = length(m);
    float disc = smoothstep(u_moon.z + 1.5, u_moon.z - 1.5, d);
    float marks = 0.62 + 0.62 * cloud(m / 90.0 + vec2(4.0, 2.0));
    vec3 moon = mix(vec3(1.0, 0.86, 0.62), u_tint, 0.45) * marks * (1.0 - 0.25 * pow(d / u_moon.z, 5.0));
    c = mix(c, moon * 1.05, disc);
    c += u_tint * (0.50 * exp(-max(0.0, d - u_moon.z) / 70.0) + 0.16 * exp(-d / 420.0)) * (1.0 - disc);
#ifdef GL_ES
    float from = -1.0;
    // phones: the clouds behind a mountain are not worked out. The picture is the same
    for (int i = 0; i < 3; i++)
    {
        float k = float(i);
        float x = p.x + u_scroll * (0.03 + 0.045 * k);
        float top = 500.0 + 46.0 * k - 150.0 * pow(noise(vec2(x * (0.0042 + 0.0013 * k) + 31.0 * k, 2.0 + k)), 1.5) - 26.0 * noise(vec2(x * 0.021 + 9.0 * k, 4.0)) - 7.0 * noise(vec2(x * 0.11, 8.0 + k));
        if (p.y > top + 1.0) from = k;
    }
    if (from < 0.0)
#endif
    for (int i = 0; i < 3; i++)
    {
        float k = float(i);
        vec2 q = p * vec2(0.0022 + 0.0011 * k, 0.0085 + 0.003 * k) + vec2(u_time * (0.010 + 0.012 * k) + u_scroll * 0.0001 * (1.0 + k), 3.0 + 7.0 * k);
        float v = cloud(q);
        float cover = 0.60 - 0.02 * k - 0.05 * smoothstep(250.0, 560.0, p.y);
        float a = smoothstep(cover, cover + 0.16, v);
        float rim = smoothstep(cover, cover + 0.05, v) * (1.0 - smoothstep(cover + 0.03, cover + 0.17, v));
        vec3 body = mix(vec3(0.10, 0.045, 0.12), vec3(0.30, 0.10, 0.17), smoothstep(cover + 0.3, cover, v));
        c = mix(c, body, a * 0.80);
        c += u_tint * rim * (0.16 + 0.60 * exp(-max(0.0, d - u_moon.z) / 120.0));
        c += vec3(0.65, 0.70, 1.0) * u_moon.w * a * v * exp(-abs(p.x - 300.0) / 360.0) * 1.5;
    }
    c += vec3(0.25, 0.25, 0.42) * u_moon.w * 0.35;
    // mountains, each row nearer and darker
    for (int i = 0; i < 3; i++)
    {
        float k = float(i);
#ifdef GL_ES
        if (k < from) continue;
#endif
        float x = p.x + u_scroll * (0.03 + 0.045 * k);
        float top = 500.0 + 46.0 * k - 150.0 * pow(noise(vec2(x * (0.0042 + 0.0013 * k) + 31.0 * k, 2.0 + k)), 1.5) - 26.0 * noise(vec2(x * 0.021 + 9.0 * k, 4.0)) - 7.0 * noise(vec2(x * 0.11, 8.0 + k));
        float on = smoothstep(top - 1.0, top + 1.0, p.y);
        vec3 far = mix(u_tint * 0.42 + vec3(0.06, 0.02, 0.10), vec3(0.055, 0.028, 0.075), (k + 0.6) / 2.8);
        c = mix(c, far + u_tint * 0.20 * smoothstep(top + 130.0, top + 250.0, p.y) * (1.0 - 0.3 * k), on);
        if (i == 1)
        {
            vec2 w = vec2(u_scroll > 0.0 ? mod(x, 2100.0) : p.x, p.y);
            float t = max(max(tower(w, 172.0, 372.0, 17.0), tower(w, 214.0, 410.0, 24.0)), max(tower(w, 128.0, 424.0, 14.0), tower(w, 262.0, 436.0, 12.0)));
            t = max(t, step(120.0, w.x) * step(w.x, 270.0) * step(458.0, p.y) * step(p.y, 560.0));
            c = mix(c, vec3(0.10, 0.045, 0.10), t);
            vec2 g = abs(w - vec2(172.0, 398.0));
            vec2 g2 = abs(w - vec2(212.0, 436.0));
            c += vec3(1.0, 0.62, 0.22) * (step(g.x, 2.6) * step(g.y, 5.0) + step(g2.x, 3.0) * step(g2.y, 5.0)) * (0.8 + 0.2 * sin(u_time * 7.0));
        }
    }
    gl_FragColor = vec4(c, 1.0);
}
