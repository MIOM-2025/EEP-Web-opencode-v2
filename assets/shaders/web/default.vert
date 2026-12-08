#version 300 es
// 与 openfl/flixel 的着色器变量约定保持一致：
// openfl 注入的顶点属性/矩阵/uniform 只认 openfl_ 前缀这些名字，
// 用 aPosition / uProjection / vTexCoord 这类自定义名会完全对不上绑定。
//
// 注意：#version 必须是文件的【第一行】。FunkinShader 用 startsWith("#version")
// 判断是否为现代 GLSL；若前面有注释就判为旧版，它会再补一套 GLSL 1.0 的
// attribute/varying 头，接着遇到我们的 #version 和 in/out 就会编译失败。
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
