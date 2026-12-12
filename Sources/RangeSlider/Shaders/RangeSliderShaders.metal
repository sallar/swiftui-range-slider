#include <metal_stdlib>
#include <SwiftUI/SwiftUI.h>

using namespace metal;

static float capsuleDistance(float2 point, float2 halfSize) {
    const float radius = halfSize.y;
    const float2 q = float2(abs(point.x) - (halfSize.x - radius), abs(point.y));
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

static half4 sourceOver(half4 foreground, half4 background) {
    return foreground + background * (1.0h - foreground.a);
}

[[ stitchable ]] half4 rangeSliderThumbLens(
    float2 position,
    SwiftUI::Layer layer,
    float2 center,
    float2 size,
    float tintSide,
    float progress,
    float isDark,
    // How much body the glass carries. A small capsule has to hold more of it
    // to read as glass at all, so macOS asks for more than iOS does.
    float bodyGain
) {
    const half4 source = layer.sample(position);
    const float2 halfSize = size * 0.5;
    const float2 local = position - center;
    const float distance = capsuleDistance(local, halfSize);
    const float coverage = smoothstep(0.8, -0.8, distance);

    // The tint carried by the selected side of the track. Sampled up front so
    // the halo below can use it too.
    const half4 selectedTrackColor = layer.sample(
        float2(center.x + tintSide * halfSize.x * 0.82, center.y)
    );

    // A light appearance grounds the bubble with a drop shadow. A dark one
    // barely shows it — there the capsule reads as lit rather than raised.
    const float2 shadowCenter = center + float2(0.0, 3.0);
    const float shadowDistance = capsuleDistance(position - shadowCenter, halfSize);
    const float shadowCoverage =
        (1.0 - smoothstep(-0.5, 9.0, shadowDistance)) *
        (1.0 - coverage) *
        progress;
    half4 result = sourceOver(
        half4(0.0h, 0.0h, 0.0h, half(mix(0.060, 0.010, isDark) * shadowCoverage)),
        source
    );

    // Light spilling out of the capsule onto the track around it. This is the
    // faint tinted halo the system control shows on a dark appearance. It is
    // strongest on the selected side, where the light comes from.
    const float haloSide = mix(
        0.55,
        1.0,
        smoothstep(-halfSize.x, halfSize.x * 0.6, local.x * tintSide)
    );
    const float halo =
        (1.0 - smoothstep(0.0, 9.0, max(distance, 0.0))) *
        (1.0 - coverage) *
        progress *
        isDark *
        haloSide *
        0.10;
    result = sourceOver(selectedTrackColor * half(halo), result);

    if (coverage <= 0.0 || progress <= 0.0) {
        return result;
    }

    const float2 normalized = local / max(halfSize, float2(1.0));
    const float lensMix = coverage * progress;
    const float opticalDepth =
        clamp(1.0 - length(normalized * float2(0.72, 1.0)), 0.0, 1.0);
    const float2 samplePosition =
        center +
        local * float2(
            1.0 - opticalDepth * 0.07,
            1.0 - opticalDepth * 0.12
        ) +
        float2(tintSide * opticalDepth * 2.6, 0.0);

    // Keep the track almost straight, like the pressed system Slider. The
    // small inward sample offset only gives it the subtle magnification and
    // color pull visible through the clear capsule.
    half4 refracted =
        layer.sample(samplePosition) * 0.60h +
        layer.sample(samplePosition + float2(-0.65, 0.0)) * 0.20h +
        layer.sample(samplePosition + float2(0.65, 0.0)) * 0.20h;

    // Glass concentrates the light it carries, so the tint reads a little
    // brighter inside the capsule than on the open track.
    refracted.rgb *= half(1.0 + 0.12 * isDark * bodyGain);

    half4 lens = mix(source, refracted, half(lensMix));

    // The system bubble is close to clear: just enough body to stay legible
    // over busy content, and clearer still on a dark appearance.
    const float bodyLight =
        mix(0.085, 0.032, isDark) * bodyGain * (1.0 + 0.30 * (1.0 - normalized.y) * 0.5);
    lens = sourceOver(
        half4(
            half3(half(bodyLight * lensMix)),
            half(bodyLight * lensMix)
        ),
        lens
    );

    const float topWash =
        (1.0 - smoothstep(-0.90, 0.30, normalized.y)) *
        coverage *
        progress *
        mix(0.030, 0.010, isDark);
    lens = sourceOver(
        half4(0.0h, 0.0h, 0.0h, half(topWash)),
        lens
    );

    // With the body this transparent, the bright rim carries most of the
    // capsule's shape — the same way it does on the system control.
    const float rim = exp(-pow(abs(distance) / 0.82, 2.0)) * progress;
    const float whiteRim =
        rim *
        clamp(
            mix(0.26, 0.30, isDark) + normalized.x * 0.07 + normalized.y * 0.10,
            0.18,
            0.46
        );
    lens = sourceOver(
        half4(
            half3(half(whiteRim)),
            half(whiteRim)
        ),
        lens
    );

    const float neutralRim =
        rim *
        (0.020 + mix(0.070, 0.030, isDark) * pow(abs(normalized.y), 2.0)) *
        (1.0 - 0.65 * smoothstep(0.0, 0.90, normalized.y));
    lens = sourceOver(
        half4(0.0h, 0.0h, 0.0h, half(neutralRim)),
        lens
    );

    const float topShade =
        rim *
        (1.0 - smoothstep(-0.78, 0.20, normalized.y)) *
        mix(0.070, 0.030, isDark);
    lens = sourceOver(
        half4(0.0h, 0.0h, 0.0h, half(topShade)),
        lens
    );

    // Pull a trace of the actual tint into the selected-side rim. This is the
    // narrow blue edge visible on the system bubble, without inventing rays.
    const float selectedSide = normalized.x * tintSide;
    const float tintRim =
        rim *
        smoothstep(0.15, 0.88, selectedSide) *
        mix(0.28, 0.38, isDark);
    lens = sourceOver(
        selectedTrackColor * half(tintRim),
        lens
    );

    const float topTint =
        rim *
        (1.0 - smoothstep(-0.78, 0.12, normalized.y)) *
        mix(0.20, 0.30, isDark);
    lens = sourceOver(
        selectedTrackColor * half(topTint),
        lens
    );

    const float bottomTint =
        rim *
        smoothstep(0.05, 0.86, normalized.y) *
        mix(0.20, 0.30, isDark);
    lens = sourceOver(
        selectedTrackColor * half(bottomTint),
        lens
    );

    // A restrained inner edge gives the capsule volume on light content
    // without turning the body into an opaque gray pill.
    const float innerEdge =
        exp(-pow(max(-distance, 0.0) / 2.9, 2.0)) *
        coverage *
        progress;
    const float bottomRight = clamp(
        0.42 - normalized.x * 0.12 - normalized.y * 0.22,
        0.0,
        1.0
    );
    lens = sourceOver(
        half4(
            0.0h,
            0.0h,
            0.0h,
            half(innerEdge * bottomRight * mix(0.045, 0.015, isDark))
        ),
        lens
    );

    return mix(result, lens, half(coverage));
}

// MARK: - iOS slider

static half4 whiteLight(float amount) {
    return half4(half(saturate(amount)));
}

static half4 shade(float amount) {
    return half4(0.0h, 0.0h, 0.0h, half(saturate(amount)));
}

static float bell(float x) {
    return exp(-x * x);
}

// The track is a premultiplied layer, transparent above and below the rail.
// Use all three coverages for dispersion so a blue ray remains visible even
// when the green ray has already left the track.
static half4 sampleGlass(SwiftUI::Layer layer, float2 point, float2 offset, float dispersion) {
    const half4 middle = layer.sample(point + offset);
    if (dispersion <= 0.0 || dot(offset, offset) < 0.01) {
        return middle;
    }
    const half4 red = layer.sample(point + offset * (1.0 - dispersion));
    const half4 blue = layer.sample(point + offset * (1.0 + dispersion));
    const half3 rgb = half3(red.r, middle.g, blue.b);
    return half4(rgb, max(max(rgb.r, rgb.g), max(rgb.b, (red.a + middle.a + blue.a) / 3.0h)));
}

[[ stitchable ]] half4 rangeSliderIOSLens(
    float2 position,
    SwiftUI::Layer layer,
    float2 center,
    float2 size,
    float progress,
    float isDark,
    float modern
) {
    const half4 source = layer.sample(position);
    const float2 p = position - center;
    const float2 halfSize = size * 0.5;
    const float amount = saturate(progress);
    if (any(abs(p) > halfSize + float2(20.0, 24.0))) {
        return source;
    }

    // Smooth the join between the flat span and the two circular caps.
    // The blend follows the radius as the thumb stretches.
    const float radius = halfSize.y;
    const float axis = max(halfSize.x - radius, 0.0);
    const float x = abs(p.x) - axis;
    const float width = radius * 0.60;
    const float blend = saturate(1.0 - abs(x) / width);
    const float2 ray = float2(sign(p.x) * (max(x, 0.0) + 0.25 * width * blend * blend), p.y);
    const float lengthRay = length(ray);
    const float2 normal = ray / max(lengthRay, 0.001);
    const float2 uv = p / halfSize;
    const float distance = lengthRay - radius + 0.22 * normal.y;
    const float coverage = 1.0 - smoothstep(-0.2, 0.2, distance);

    // The soft shadow falls well below the lifted thumb. In dark mode the
    // older glass spills a small amount of light onto the surface instead.
    const float shadow = capsuleDistance(p - float2(0, 6.5), halfSize);
    const float spill = modern
        ? bell(shadow / 6.0) * smoothstep(-0.2, 0.8, normal.y)
        : bell(max(shadow + 6.0, 0.0) / 8.5);
    const float contact = bell((distance - 0.25) / 0.52);
    const float edge = mix(0.16, 0.24, abs(normal.x));
    half4 outside = sourceOver(shade((1.0 - isDark) * mix(0.094, 0.074, modern) * spill
                                    + modern * (edge * contact + 0.009 * bell(distance / 2.0))), source);
    if (!modern) {
        const half4 light = isDark ? half4(0.055h, 0.075h, 0.09h, 0.09h)
                                  : half4(0.0h, 0.01h, 0.019h, 0.02h);
        outside = sourceOver(light * half(spill), outside);
    }
    if (coverage == 0.0) {
        return mix(source, outside, half(amount));
    }

    // A flat center keeps the actual tint boundary and ticks in place. The
    // narrow rolled edge on 26 pulls the rail all the way around the rim.
    // On 27 the path is shorter and the color split is barely visible.
    const float depth = max(-distance, 0.0);
    const float bevel = min(9.0, radius);
    const float slope = saturate(1.0 - depth / bevel);
    const float bend = bevel * slope * slope * mix(2.6, 1.12, modern)
                     / (1.0 + depth * mix(0.75, 2.5, modern));
    const float2 offset = -normal * min(bend, radius + 1.5);
    const float dispersion = mix(0.22, 0.0264, modern);

    // During pickup and release the rail comes into focus through the glass.
    const float grazing = abs(normal.y);
    const float focus = smoothstep(0.55, 1.0, amount);
    // The brief overshoot on pickup also magnifies the rail. At rest
    // through the lens it returns to almost its original thickness.
    const float lift = clamp((progress - 1.0) * 2.8, 0.0, 0.25);
    const float magnification = 0.02 + lift + 0.24 * amount * (1.0 - focus);
    const float2 point = position - float2(0, p.y * magnification);
    half4 rail = sampleGlass(layer, point, offset, dispersion);
    if (depth < bevel) {
        const float2 spread = float2(0, mix(1.45, 0.55, modern) * slope);
        const half4 blurred = (layer.sample(point + offset + spread)
                             + layer.sample(point + offset - spread)) * 0.5h;
        rail = mix(rail, blurred, half(mix(0.48, 0.26, modern) * slope));
        if (!modern) {
            rail *= half(1.0 - 0.83 * grazing * slope);
        }
    }
    if (focus < 1.0) {
        const float blur = 1.8 * (1.0 - focus);
        const float2 dx = float2(blur, 0), dy = float2(0, blur);
        const half4 soft = (layer.sample(point + offset + dx) + layer.sample(point + offset - dx)
                          + layer.sample(point + offset + dy) + layer.sample(point + offset - dy)) * 0.25h;
        rail = mix(rail, soft, half((1.0 - focus) * 0.8));
        // The tint disappears under the opaque thumb before it shrinks.
        rail *= half(mix(smoothstep(0.35, 0.95, amount), 1.0, smoothstep(0.35, 0.95, abs(uv.x))));
    }

    const float top = modern
        ? bell((uv.y + 0.48) / 0.29) + 0.43 * bell((uv.y + 0.89) / 0.17)
        : bell((uv.y + 0.92) / 0.43);
    const float cap = smoothstep(0.48, 0.95, abs(uv.x));
    const float wash = mix(0.03 + 0.12 * top + 0.065 * cap * (1.0 - smoothstep(-0.5, 0.35, uv.y)),
                           0.09 * top, modern);
    const half4 body = isDark ? whiteLight(0.05 - 0.018 * top) : shade(wash);
    half4 lens = sourceOver(whiteLight(0.052), sourceOver(rail, body));
    lens.rgb = min(lens.rgb + rail.rgb * 0.035h, half3(lens.a));
    const float line = bell((depth - 0.35) / 0.45);
    if (modern) {
        const float side = bell((abs(uv.x) - 0.83) / 0.19);
        lens = sourceOver(shade(side * mix(0.022, 0.16, isDark)), lens);
        const float sheen = grazing * (line * 0.16 + 0.052 * bell(depth / 3.0));
        lens = sourceOver(whiteLight(sheen * mix(0.4, 1.0, isDark)), lens);
    } else {
        // The narrow reflection along the top follows the tint boundary.
        const float topRim = line * smoothstep(0.1, 0.9, -normal.y);
        const half4 reflection = layer.sample(float2(position.x, center.y));
        lens = sourceOver(reflection * half(topRim * mix(0.24, 0.055, isDark)), lens);
        const float bounce = smoothstep(-0.2, 0.9, normal.y);
        lens = sourceOver(whiteLight(bounce * line * 0.23), lens);
    }
    return mix(mix(source, outside, half(amount)), lens, half(coverage * smoothstep(0.0, 0.5, amount)));
}
