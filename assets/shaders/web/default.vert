#version 300 es
precision highp float;

uniform mat4 uProjection;
uniform mat4 uView;
uniform vec2 uTextureSize;

in vec2 aPosition;
in vec2 aTexCoord;
in vec4 aColor;

out vec2 vTexCoord;
out vec4 vColor;

void main()
{
    vTexCoord = aTexCoord;
    vColor = aColor;
    gl_Position = uProjection * uView * vec4(aPosition, 0.0, 1.0);
}