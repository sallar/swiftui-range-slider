import SwiftUI

/// The iOS 26 and 27 look: a Liquid Glass thumb that grows under the finger, turns
/// into clear glass that refracts the track beneath it, and stretches along the
/// direction of travel.
@available(iOS 26.0, macOS 26.0, *)
struct LiquidGlassSliderStyle: RangeSliderStyle {
    static var usesIOS27Appearance: Bool {
        if #available(iOS 27, *) { return true }
        return false
    }

    var metrics: RangeSliderMetrics {
        RangeSliderMetrics(
            thumbSize: CGSize(width: 37, height: 24),
            pressedThumbSize: CGSize(width: 172.0 / 3, height: 112.0 / 3),
            trackHeight: 17.0 / 3,
            controlHeight: 35,
            canvasHeight: 58,
            valueLabelSpacing: 8,
            pressAnimation: .spring(response: 0.215, dampingFraction: 0.61),
            releaseAnimation: .spring(response: 0.43, dampingFraction: 0.73),
            stretch: ThumbStretch(isDirectional: !Self.usesIOS27Appearance),
            jumpsToPress: false,
            marksSteps: false,
            drawsLabel: false,
            valueLabelStyle: .plain
        )
    }

    func track(_ configuration: RangeSliderTrackConfiguration) -> some View {
        LiquidGlassTrack(configuration: configuration, metrics: metrics)
    }

    func thumb(_ configuration: RangeSliderThumbConfiguration) -> some View {
        LiquidGlassThumb(
            progress: configuration.isPressed ? 1 : 0,
            stretch: configuration.stretch,
            metrics: metrics
        )
    }
}

// MARK: - Track

@available(iOS 26.0, macOS 26.0, *)
private struct LiquidGlassTrack: View {
    var configuration: RangeSliderTrackConfiguration
    var metrics: RangeSliderMetrics

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let size = configuration.size

        rails
            .frame(width: size.width, height: size.height)
            .padding(.horizontal, Self.lensCanvasInset)
            .padding(.vertical, Self.shadowInset)
            // Apply the lens once to the complete rail, including its ticks.
            // Separate layers would each add a rim, body and shadow.
            .compositingGroup()
            .modifier(
                PressedThumbLens(
                    center: CGPoint(
                        x: configuration.activeThumbX + Self.lensCanvasInset,
                        y: size.height / 2 + Self.shadowInset
                    ),
                    tintSide: configuration.selectedSide,
                    progress: configuration.pressProgress,
                    stretch: configuration.stretch,
                    isEnabled: !reduceTransparency,
                    isDark: colorScheme == .dark,
                    metrics: metrics,
                    sampleOffset: CGSize(width: Self.lensCanvasInset, height: 30),
                    bodyGain: 1
                )
            )
            // Keep the extra canvas for the lens and shadow out of layout
            // and hit testing.
            .frame(width: size.width, height: size.height)
    }

    private var rails: some View {
        ZStack(alignment: .leading) {
            Capsule()
                .fill(Color.sliderTrack)
                .frame(height: metrics.trackHeight)

            Capsule()
                .fill(.tint)
                .frame(
                    width: max(configuration.upperX - configuration.lowerX, 0),
                    height: metrics.trackHeight
                )
                .offset(x: configuration.lowerX)

            // Ticks sit below the track and keep the same color on both sides
            // of the selection, so the thumbs pass over them. They are drawn
            // rather than laid out because a tick is smaller than a point:
            // rounding its frame to the pixel grid would cost it its softness.
            if !configuration.tickPositions.isEmpty {
                Canvas { context, size in
                    let color = Color.sliderTick
                    let y = size.height / 2 + Self.tickCenterOffset
                    for x in configuration.tickPositions {
                        let rect = CGRect(
                            x: x - Self.tickDiameter / 2,
                            y: y - Self.tickDiameter / 2,
                            width: Self.tickDiameter,
                            height: Self.tickDiameter
                        )
                        context.fill(Circle().path(in: rect), with: .color(color))
                    }
                }
            }
        }
    }

    /// How much room the lens needs on either side of the track to render.
    static let lensCanvasInset: CGFloat = 44
    static let shadowInset: CGFloat = 10

    static let tickDiameter: CGFloat = (17.0 / 3) / 2
    /// The gap between the bottom of the track and the top of a tick.
    static let tickSpacing: CGFloat = 4.25
    static let tickCenterOffset: CGFloat = (17.0 / 3) / 2 + tickSpacing + tickDiameter / 2
}

// MARK: - Thumb

@available(iOS 26.0, macOS 26.0, *)
@Animatable
private struct LiquidGlassThumb: View {
    var progress: CGFloat
    var stretch: CGFloat
    @AnimatableIgnored var metrics: RangeSliderMetrics

    @AnimatableIgnored
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let size = metrics.size(progress: progress, stretch: stretch)
        Capsule()
            .fill(.white)
            // While the thumb is held, the glass lens drawn over the track
            // stands in for it.
            .opacity(reduceTransparency ? 1 : 1 - min(max(progress, 0), 1))
            .frame(width: size.width, height: size.height)
            .shadow(color: .black.opacity(0.125), radius: 5.2, y: 1.25)
    }
}
