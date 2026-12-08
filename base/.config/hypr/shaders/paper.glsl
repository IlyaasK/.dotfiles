#version 300 es
// Paper Mode Paper preset, Copyright (c) 2026 Prathamesh, MIT license.
// License: paper-mode.LICENSE in this directory.
precision mediump float;
in vec2 v_texcoord;
layout(location = 0) out vec4 fragColor;
uniform sampler2D tex;

void main() {
    vec4 pixColor = texture(tex, v_texcoord);
    float gray = dot(pixColor.rgb, vec3(0.2126, 0.7152, 0.0722));
    gray = gray * gray * (3.0 - 2.0 * gray);
    vec3 paperColor = vec3(gray * 1.02, gray * 1.0, gray * 0.95);
    fragColor = vec4(paperColor, pixColor.a);
}
