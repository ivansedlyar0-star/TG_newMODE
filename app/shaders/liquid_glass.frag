#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec2 sourceSize;
    vec4 sourceRectPx;
    float cornerRadius;
    float glassOpacity;
    float highlightStrength;
    float refractionStrength;
    float isLight;
    vec4 tintColor;
};

layout(binding = 1) uniform sampler2D srcTex;

float sdRoundedBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + vec2(r);
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

vec2 sdRoundedBoxGrad(vec2 p, vec2 b, float r) {
    vec2 s = vec2(p.x >= 0.0 ? 1.0 : -1.0, p.y >= 0.0 ? 1.0 : -1.0);
    vec2 q = abs(p) - b + vec2(r);
    if (q.x > 0.0 && q.y > 0.0) {
        return s * normalize(q + vec2(1e-5));
    }
    if (q.x > q.y) return vec2(s.x, 0.0);
    return vec2(0.0, s.y);
}

vec3 adjustSaturation(vec3 c, float sat) {
    float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
    return mix(vec3(luma), c, sat);
}

void main() {
    vec2 halfSize = max(itemSize * 0.5, vec2(1.0));
    float maxR = min(halfSize.x, halfSize.y);
    float r = clamp(cornerRadius, 0.0, maxR);
    vec2 p = (qt_TexCoord0 - vec2(0.5)) * itemSize;

    float d = sdRoundedBox(p, halfSize, r);
    float mask = 1.0 - smoothstep(-0.8, 0.8, d);
    if (mask <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 grad = sdRoundedBoxGrad(p, halfSize, r);

    // Optical bezel lensing band (keeps center text distortion-free, curves light near rim)
    float bezel = clamp(min(itemSize.x, itemSize.y) * 0.28, 7.0, 28.0);
    float edgeT = clamp(1.0 + d / bezel, 0.0, 1.0);
    float lens = edgeT * edgeT * (3.0 - 2.0 * edgeT);

    // Map pixel coordinate to the shared blurred wallpaper texture
    vec2 safeSrc = max(sourceSize, vec2(1.0));
    vec2 baseUv = (sourceRectPx.xy + qt_TexCoord0 * sourceRectPx.zw) / safeSrc;

    // Subtle Snell refraction pull along outward SDF normal + micro chromatic dispersion
    float bendPx = lens * refractionStrength * min(bezel * 0.42, 11.0);
    vec2 refrOffset = (-grad * bendPx) / safeSrc;
    float dispScale = 0.22 * lens * refractionStrength;
    vec2 dispVec = (grad * dispScale * 2.5) / safeSrc;

    vec2 uvR = clamp(baseUv + refrOffset + dispVec, vec2(0.001), vec2(0.999));
    vec2 uvG = clamp(baseUv + refrOffset,           vec2(0.001), vec2(0.999));
    vec2 uvB = clamp(baseUv + refrOffset - dispVec, vec2(0.001), vec2(0.999));

    vec3 bg = vec3(
        texture(srcTex, uvR).r,
        texture(srcTex, uvG).g,
        texture(srcTex, uvB).b
    );

    // Vibrancy lift + smoked dark / pearl light optical tint (iOS 26 Liquid Glass look)
    if (isLight > 0.5) {
        bg = adjustSaturation(bg, 1.24);
        bg = mix(bg, vec3(1.0), 0.16);
    } else {
        bg = adjustSaturation(bg, 1.20);
        bg *= 0.88;
    }

    float tintMix = clamp(glassOpacity * (isLight > 0.5 ? 0.62 : 0.72), 0.04, 0.90);
    vec3 col = mix(bg, tintColor.rgb, tintMix);

    // Soft internal top-curve meniscus sheen
    float topSheen = smoothstep(0.0, 0.42, 1.0 - qt_TexCoord0.y)
                   * smoothstep(-bezel * 1.1, -1.0, d)
                   * (isLight > 0.5 ? 0.18 : 0.09)
                   * highlightStrength;
    col += vec3(topSheen);

    // Dual-angle Fresnel specular rim catchlight (crisp top-left + softer bottom-right bounce)
    float rim = smoothstep(-2.4, -0.5, d) * (1.0 - smoothstep(-0.35, 0.75, d));
    vec2 lightDir = normalize(vec2(-0.68, -0.73));
    float specMain = pow(max(dot(grad, lightDir), 0.0), 2.0);
    float specBack = pow(max(dot(grad, -lightDir), 0.0), 2.6) * 0.56;
    float baseRim = isLight > 0.5 ? 0.28 : 0.14;
    float rimAlpha = clamp((baseRim + specMain * 0.72 + specBack * 0.48) * highlightStrength, 0.0, 0.92);

    vec3 rimColor = isLight > 0.5 ? vec3(1.0, 1.0, 1.0) : vec3(0.95, 0.97, 1.0);
    col = mix(col, rimColor, rim * rimAlpha);

    // Tiny inner refractive shadow on bottom rim for dark mode depth
    float innerRim = smoothstep(-3.2, -1.2, d) * (1.0 - smoothstep(-1.2, -0.1, d));
    float innerDark = max(dot(grad, -lightDir), 0.0) * (isLight > 0.5 ? 0.05 : 0.16) * highlightStrength;
    col *= (1.0 - innerRim * innerDark);

    float outA = mask * qt_Opacity;
    fragColor = vec4(col * outA, outA);
}
