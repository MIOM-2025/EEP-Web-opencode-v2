// 与 openfl/flixel 的着色器变量约定保持一致。
// openfl 注入的顶点属性/矩阵/uniform 只认 openfl_ 前缀这些名字；
// 原来写的 aPosition / uProjection / vTexCoord 完全对不上绑定，
// 结果用这套着色器的相机渲染不出任何东西（画面全空）。
#version 300 es
precision highp float;

in vec4 openfl_Position;
in vec2 openfl_TextureCoord;
in float openfl_Alpha;

uniform mat4 openfl_Matrix;
uniform vec2 openfl_TextureSize;

out vec2 openfl_TextureCoordv;
out float openfl_Alphav;

void main()
{
    openfl_TextureCoordv = openfl_TextureCoord;
    openfl_Alphav = openfl_Alpha;
    gl_Position = openfl_Matrix * openfl_Position;
}
