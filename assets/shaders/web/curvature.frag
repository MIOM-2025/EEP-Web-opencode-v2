#version 300 es
// 中性直通着色器：#version 必须在第一行（见 default.vert 的说明）。
// mod 的 curvature.frag 是旧版 GLSL(#pragma header)，不能和现代顶点着色器混用，
// 这里提供一个能编译的替代，视觉上不改变画面。
precision highp float;

uniform sampler2D openfl_Texture;
uniform vec2 openfl_TextureSize;

in vec2 openfl_TextureCoordv;

out vec4 fragColor;

void main()
{
    fragColor = texture(openfl_Texture, openfl_TextureCoordv);
}
