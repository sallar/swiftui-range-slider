import Foundation
import Testing
@testable import RangeSlider

struct ThumbMotionTests {
    @Test func dragDirection() {
        guard #available(iOS 26, macOS 26, *) else { return }
        let older = ThumbStretch(isDirectional: true)
        let newer = ThumbStretch(isDirectional: false)
        #expect(older.amount(separation: -10) < 0)
        #expect(older.amount(separation: 10) > 0)
        #expect(newer.amount(separation: -10) == newer.amount(separation: 10))
        #expect(newer.amount(separation: 10) > 0)
    }

    @Test func smallCorrectionsAndFastFlicks() {
        guard #available(iOS 26, macOS 26, *) else { return }
        let motion = ThumbStretch(isDirectional: true)
        #expect(motion.amount(separation: 0) == 0)
        #expect(motion.amount(separation: 1) == 0)
        #expect(motion.amount(separation: -1) == 0)
        #expect(motion.amount(separation: 5) < motion.amount(separation: 12))
        #expect(motion.amount(separation: 50) == motion.amount(separation: 500))
    }

    @Test(arguments: [-100.0, -8, 0, 8, 100])
    func deformationPreservesArea(separation: Double) throws {
        guard #available(iOS 26, macOS 26, *) else { return }
        let metrics = LiquidGlassSliderStyle().metrics
        let motion = try #require(metrics.stretch)
        let stretch = motion.amount(separation: separation)
        for progress: CGFloat in [0, 0.5, 1, 1.1] {
            let size = metrics.size(progress: progress, stretch: stretch)
            let base = metrics.size(progress: progress, stretch: 0)
            #expect(size.width >= size.height)
            #expect(abs(size.width * size.height - base.width * base.height) < 0.001)
        }
    }
}
