#ifdef GL_ES
precision highp float;
#endif
// A character with light: a second page says how each point leans and where it glows. The page turns and bends with the drawing,
// so the direction of the picture on the screen is worked out from how the coordinates change from one pixel to the next.
varying vec2 v_uv;
varying vec2 v_place;
varying vec4 v_colour;
varying vec4 v_turn;
varying vec3 v_page;

uniform sampler2D u_lean;
uniform vec4 u_set;       // grid view 0 to 1, lightning, glow, how dark it is as a whole
uniform vec4 u_fire;      // x, y, reach, power of the fire
uniform vec3 u_fire_tint;
uniform vec3 u_tint;      // the light of the horizon
uniform vec4 u_cut;       // x of a cut, side to keep (0: all)
uniform vec4 u_sweep;     // the look inside shows between x and y; z: how much of the drawing is left there

void main()
{
    vec4 t = texture2D(gm_BaseTexture, v_uv);
    if (t.a < 0.01) discard;
    if (u_cut.y != 0.0 && (v_place.x - u_cut.x) * u_cut.y < 0.0) discard;
    vec3 lean = texture2D(u_lean, v_uv).rgb;
    vec2 a = lean.xy * 2.0 - 1.0;
#ifndef GL_ES
    vec2 px = vec2(dFdx(v_uv.x), dFdy(v_uv.x));
    vec2 py = vec2(dFdx(v_uv.y), dFdy(v_uv.y));
    vec2 sx = vec2(dFdx(v_place.x), dFdy(v_place.x));
    vec2 sy = vec2(dFdx(v_place.y), dFdy(v_place.y));
    float det = sx.x * sy.y - sx.y * sy.x;
    float safe = abs(det) < 0.0000001 ? 1.0 : det;
    vec2 gu = vec2(px.x * sy.y - px.y * sy.x, px.y * sx.x - px.x * sx.y) / safe;
    vec2 gv = vec2(py.x * sy.y - py.y * sy.x, py.y * sx.x - py.x * sx.y) / safe;
    vec2 s = normalize(gu + vec2(0.0000001)) * a.x + normalize(gv + vec2(0.0000001)) * a.y;
#else
    // Without dFdx: the iPhone and the Android emulator refuse it in GameMaker, with an #extension line too.
    // v_turn and v_page are mixed between the corners. How far they are from the same products made here tells how the page lies on the
    // screen: tu and tv run along its two sides, gu and gv are what the lines above find
    vec4 c4 = v_turn - vec4(v_uv.x * v_place, v_uv.y * v_place);
    vec3 c3 = v_page - vec3(v_uv * v_uv, v_uv.x * v_uv.y);
    vec2 tu = c4.xy * c3.y - c4.zw * c3.z;
    vec2 tv = c4.zw * c3.x - c4.xy * c3.z;
    float hand = tu.x * tv.y - tu.y * tv.x < 0.0 ? -1.0 : 1.0;
    vec2 gu = vec2(tv.y, -tv.x) * hand, gv = vec2(-tu.y, tu.x) * hand;
    vec2 s = gu / max(length(gu), 1.0e-20) * a.x + gv / max(length(gv), 1.0e-20) * a.y;
    // that fades to nothing at the edges of a triangle: there, take the page as only turned, or turned and seen from behind
    vec2 front = vec2(c4.x + c4.w, c4.z - c4.y), back = vec2(c4.x - c4.w, c4.z + c4.y);
    float side = dot(front, front) >= dot(back, back) ? 1.0 : -1.0;
    vec2 way = side > 0.0 ? front : back;
    way /= max(length(way), 0.0000001);
    float size = max(c3.x + c3.y, 1.0e-12);
    s = mix(vec2(way.x, -way.y * side) * a.x + vec2(way.y, way.x * side) * a.y, s, smoothstep(0.002, 0.01, (c3.x * c3.y - c3.z * c3.z) / (size * size)));
#endif
    vec3 n = vec3(s, sqrt(max(0.04, 1.0 - dot(s, s))));
    vec3 skin = t.rgb;
    // a cool key light from the upper left, the sky, and the horizon behind on both sides
    vec3 key = normalize(vec3(-0.50, -0.62, 0.60));
    float k = max(0.0, dot(n, key));
    vec3 light = vec3(0.19, 0.16, 0.26) * (1.1 - 0.5 * n.y) + vec3(1.0, 0.90, 0.88) * k * 0.98;
    light += u_tint * max(0.0, dot(n, normalize(vec3(0.85, 0.10, 0.12)))) * 0.55;
    light += vec3(0.75, 0.82, 1.0) * u_set.y * (0.4 + 1.2 * k);
    vec3 d = vec3(u_fire.xy - v_place, 110.0);
    float far = length(d);
    vec3 fd = d / far;
    float fall = u_fire.w / (1.0 + far * far / (u_fire.z * u_fire.z));
    light += u_fire_tint * (0.25 + max(0.0, dot(n, fd))) * fall;
    vec3 c = skin * light * u_set.w;
    c += vec3(1.0, 0.92, 0.86) * pow(max(0.0, dot(n, normalize(key + vec3(0.0, 0.0, 1.0)))), 30.0) * 0.34 * u_set.w;
    c += u_fire_tint * pow(max(0.0, dot(n, normalize(fd + vec3(0.0, 0.0, 1.0)))), 24.0) * fall * 0.30;
    float rim = pow(1.0 - n.z, 2.4);
    c += u_tint * rim * (max(0.0, n.x) * 0.95 + max(0.0, -n.x) * 0.40 + max(0.0, -n.y) * 0.35);
    c += (skin * 0.7 + u_fire_tint * 0.45) * lean.b * u_set.z;
    float view = u_set.x * smoothstep(u_sweep.x - 1.0, u_sweep.x + 1.0, v_place.x) * smoothstep(u_sweep.y + 1.0, u_sweep.y - 1.0, v_place.x);
    float grey = dot(c, vec3(0.3, 0.5, 0.2));
    float line = pow(1.0 - n.z, 1.5);
    c = mix(c, vec3(0.015, 0.05, 0.12) + vec3(0.12, 0.40, 0.72) * (grey * 1.15 + line * 0.5) + vec3(0.55, 0.36, 0.05) * smoothstep(0.42, 0.62, min(skin.r, skin.g * 1.25) - skin.b), view * 0.95);
    if (u_cut.y != 0.0) c += u_fire_tint * exp(-abs(v_place.x - u_cut.x) / 9.0) * 1.8;
    gl_FragColor = vec4(c, t.a * mix(1.0, u_sweep.z, view)) * v_colour;
}
