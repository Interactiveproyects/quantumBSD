#version 440
// AeroShell KWin advanced.frag adapted to Qt Quick. Original and license in assets/winztum/aero/source.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 place;
    vec4 tint;
    vec2 surfaceSize;
};
layout(binding = 1) uniform sampler2D texUnit;
void main()
{
    vec2 uv = (place.xy + qt_TexCoord0 * surfaceSize) / max(place.zw, vec2(1.0));
    vec2 halfpixel = vec2(4.0) / max(place.zw, vec2(1.0));
    float offset = 3.0;
    vec4 sum = texture(texUnit, uv + vec2(-halfpixel.x * 2.0, 0.0) * offset);
    sum += texture(texUnit, uv + vec2(-halfpixel.x, halfpixel.y) * offset) * 2.0;
    sum += texture(texUnit, uv + vec2(0.0, halfpixel.y * 2.0) * offset);
    sum += texture(texUnit, uv + vec2(halfpixel.x, halfpixel.y) * offset) * 2.0;
    sum += texture(texUnit, uv + vec2(halfpixel.x * 2.0, 0.0) * offset);
    sum += texture(texUnit, uv + vec2(halfpixel.x, -halfpixel.y) * offset) * 2.0;
    sum += texture(texUnit, uv + vec2(0.0, -halfpixel.y * 2.0) * offset);
    sum += texture(texUnit, uv + vec2(-halfpixel.x, -halfpixel.y) * offset) * 2.0;

    sum /= 12.0;
    vec4 color = tint;
    //vec4 adjustedColor = color;
    vec3 primaryColor   = color.rgb;
    vec3 secondaryColor = color.rgb;
    vec3 primaryLayer   = primaryColor * 0.43; //pow(0.43, 1.1);
    vec3 secondaryLayer = (secondaryColor * dot(sum.xyz, vec3(0.299, 0.587, 0.114))) * 0.25;
    vec3 blurLayer      = sum.xyz * 0.57;

    vec4 result = vec4(primaryLayer + secondaryLayer + blurLayer, 1.0);
    fragColor = result * qt_Opacity;
}
