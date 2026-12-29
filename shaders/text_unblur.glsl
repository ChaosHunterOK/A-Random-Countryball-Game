#ifdef GL_ES
precision highp float;
#endif

uniform float threshold;
uniform float softness;
uniform vec4 tintColor;

vec4 effect(vec4 color, Image tex, vec2 uv, vec2 px) {
    vec4 texColor = Texel(tex, uv);
    if (texColor.a <= 0.001) {
        return vec4(0.0);
    }
    if (texColor.a >= 0.999) {
        return texColor * color;
    }
    float edge0 = threshold - softness;
    float edge1 = threshold + softness;
    float alpha = smoothstep(edge0, edge1, texColor.a);
    vec3 rgb = mix(texColor.rgb, tintColor.rgb, alpha);
    return vec4(rgb, alpha) * color;
}