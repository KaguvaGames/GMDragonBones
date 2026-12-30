varying vec2 v_place;
varying vec4 v_light;
varying vec3 v_more;

uniform float u_page;   // 1.0 when the page is already multiplied by its alpha

void main()
{
    vec4 t = texture2D(gm_BaseTexture, v_place);
    vec3 c = mix(t.rgb * t.a, t.rgb, u_page);
    // The animation may multiply the picture and add to it.
    gl_FragColor = vec4(clamp(c * v_light.rgb + v_more * t.a, 0.0, t.a), t.a) * v_light.a;
}
