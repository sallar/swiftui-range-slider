# RangeSlider

A SwiftUI slider with two thumbs for selecting a `ClosedRange<Double>` on iOS and macOS. Drag either thumb to change one end of the range. On iOS 26 and later, a Metal shader recreates the system slider’s Liquid Glass using public SwiftUI APIs.

| iOS 26 | iOS 27 |
| --- | --- |
| ![Both thumbs moving on iOS 26. The glass narrows on leftward drags and picks up blue around the rim.](Documentation/drag-ios26.gif) | ![Both thumbs moving on iOS 27. The glass stretches in either direction and has a more neutral rim.](Documentation/drag.gif) |

These Simulator recordings play at half speed. Watch the upper thumb as it moves left. On iOS 26 it narrows and the blue track wraps around the rim. On iOS 27 it widens in either direction and the rim stays more neutral.

## Quick start

In Xcode, add `https://github.com/sallar/swiftui-range-slider.git` as a package dependency and link the `RangeSlider` product.

For Swift Package Manager, add the package to `Package.swift` and include `.product(name: "RangeSlider", package: "swiftui-range-slider")` in your target’s dependencies.

```swift
.package(url: "https://github.com/sallar/swiftui-range-slider.git", from: "1.2.0")
```

The default bounds are `0...1`. Bind the slider to a single range.

```swift
import SwiftUI
import RangeSlider

struct ContentView: View {
    @State private var range = 0.2...0.8

    var body: some View {
        RangeSlider(range: $range)
    }
}
```

### Requirements

- Swift 6.2 or later and Xcode 26 or later
- iOS 18 or later, or macOS 26 or later
- Tick marks require iOS 26 or macOS 26

The package can be added to a macOS 15 target. Guard uses of `RangeSlider` with `if #available(macOS 26, *)` in that case.

## Examples

### Bounds, steps, and tint

Use `in:` for the full range and `step:` for the distance between values. The editing callback fires when a drag begins and ends. The binding updates throughout the drag, even while the glass is settling.

```swift
@State private var price = 100.0...400.0

var body: some View {
    RangeSlider(range: $price, in: 0...500, step: 10) { editing in
        print(editing ? "Began editing" : "Ended editing")
    }
    .tint(.orange)
}
```

### Tick marks

Use SwiftUI’s `SliderTick` to mark every step. Both thumbs snap to the marked values.

```swift
RangeSlider(range: $rating, in: 0...10, step: 1, tick: { SliderTick($0) })
```

You can also list the allowed positions individually.

```swift
RangeSlider(range: $position) {
    SliderTick(0.25)
    SliderTick(0.5)
    SliderTick(0.75)
}
```

### Value labels

```swift
RangeSlider(
    range: $volume,
    in: 0...10,
    minimumValueLabel: { Image(systemName: "speaker.fill") },
    maximumValueLabel: { Image(systemName: "speaker.wave.3.fill") }
)
```

Pass a `Text` view as the optional `label` to name the control for VoiceOver. macOS also displays it before the slider.

## Compare with the system slider

Open [RangeSliderExample.xcodeproj](Example/RangeSliderExample.xcodeproj) in Xcode and run it on iOS or macOS. Each pair shows SwiftUI’s `Slider` above `RangeSlider`. Switch appearances or turn on layout outlines to compare their sizes.

| iOS 26.5 · Dark | iOS 27 · Light |
| --- | --- |
| ![Dark iOS comparison with the upper range thumb held, followed by value labels, step ticks, custom ticks, and an orange tint.](Documentation/showcase-dark.png) | ![Light iOS comparison with the lower range thumb held and the same four configurations.](Documentation/showcase-light.png) |

| macOS · Light | macOS · Dark |
| --- | --- |
| ![System and range sliders in light appearance on macOS.](Documentation/macos-light.png) | ![System and range sliders in dark appearance on macOS.](Documentation/macos-dark.png) |

## Interaction and accessibility

- Drag anywhere on the track to move the nearest thumb. On macOS, clicking the track also moves that thumb to the pointer.
- The thumbs can meet but cannot cross. When they overlap, drag left to move the lower bound or right to move the upper bound.
- VoiceOver exposes the minimum and maximum as separate adjustable values. With ticks, each adjustment moves to the next tick.
- Reduce Transparency keeps the pressed thumb opaque. On iOS 18, the slider always uses a circular, opaque thumb.

## How the glass works

The [Metal shader](Sources/RangeSlider/Shaders/RangeSliderShaders.metal) samples the track and its ticks together. The center stays clear while the curved edge bends the track. Content behind the slider can show through the glass, but only the slider’s own track and ticks are refracted.

On iOS 26 and later, [two springs](Sources/RangeSlider/RangeSlider.swift) follow the thumb’s travel at different speeds. Their separation controls how much the thumb stretches. When you pause or reach a bound, the springs catch up and the thumb returns to its resting shape. The slider picks the motion and rim lighting for the running iOS version automatically.

## License

[MIT](LICENSE)
