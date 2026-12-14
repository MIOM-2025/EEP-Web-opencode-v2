#version 300 es
precision highp float;

uniform float intensity;
uniform float iTime;
uniform sampler2D openfl_Texture;
in vec2 openfl_TextureCoordv;

float rand(vec2 co)
{
    return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453);
}

out vec4 fragColor;

void main()
{
    vec2 uv = openfl_TextureCoordv;

    vec2 offset = vec2(0.0);

    offset.x += sin(uv.y * 18.0 + iTime * 6.0) * 0.025;
    offset.x += sin(uv.y * 42.0 - iTime * 4.0) * 0.012;

    offset.y += cos(uv.x * 20.0 + iTime * 5.0) * 0.018;
    offset.y += sin((uv.x + uv.y) * 16.0 - iTime * 7.0) * 0.015;

    vec2 center = uv - 0.5;
    float dist = length(center);

    offset += normalize(center + 0.0001) *
              sin(dist * 35.0 - iTime * 10.0) *
              0.03;

    offset *= intensity;
    
    vec2 rUV = uv + offset;
    vec2 gUV = uv + offset * 0.5;
    vec2 bUV = uv - offset * 0.8;

    float r = texture(openfl_Texture, rUV).r;
    float g = texture(openfl_Texture, gUV).g;
    float b = texture(openfl_Texture, bUV).b;

    vec4 col = vec4(r, g, b, 1.0);

    fragColor = col;
}