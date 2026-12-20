#version 440
// plank's hover "lighten" (DockRenderer.vala): the icon is painted onto itself with
// Cairo's ADD operator at alpha `lighten`, i.e. premultiplied colour * (1 + lighten),
// saturated at 1.  Rebuild the .qsb after editing:
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o lighten.frag.qsb lighten.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float lighten;
};
layout(binding = 1) uniform sampler2D source;
void main() {
    vec4 c = texture(source, qt_TexCoord0);
    fragColor = min(c * (1.0 + lighten), vec4(1.0)) * qt_Opacity;
}
