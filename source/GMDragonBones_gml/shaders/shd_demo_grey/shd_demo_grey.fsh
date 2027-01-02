// Without colours: an example of a game's own shader on a character.
#ifdef GL_ES
precision highp float; // phones start with half precision, which ends at 65504
#endif
varying vec2 v_uv;
varying vec2 v_place;
varying vec4 v_colour;

void main()
{
    vec4 c = texture2D(gm_BaseTexture, v_uv) * v_colour;
    gl_FragColor = vec4(vec3((c.r + c.g + c.b) / 3.0), c.a);
}
