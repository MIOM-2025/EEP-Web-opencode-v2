#version 300 es
precision highp float;

// SHADER BY LUNAR

uniform float sat;
uniform sampler2D openfl_Texture;
in vec2 openfl_TextureCoordv;

mat4 saturationMatrix( float saturation )
{
    vec3 luminance = vec3( 0.3086, 0.6094, 0.0820 );
    
    float oneMinusSat = 1.0 - saturation;
    
    vec3 red = vec3( luminance.x * oneMinusSat );
    red += vec3( saturation, 0, 0 );
    
    vec3 green = vec3( luminance.y * oneMinusSat );
    green += vec3( 0, saturation, 0 );
    
    vec3 blue = vec3( luminance.z * oneMinusSat );
    blue += vec3( 0, 0, saturation );
    
    return mat4( red,     0,
                 green,   0,
                 blue,    0,
                 0, 0, 0, 1 );
}

out vec4 fragColor;

void main(void)
{ 
    fragColor = saturationMatrix(sat) * texture(openfl_Texture, openfl_TextureCoordv);
}