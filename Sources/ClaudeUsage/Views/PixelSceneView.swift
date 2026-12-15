import CoreGraphics
import SwiftUI
import UsageCore

/// The pixel scene. One image per frame, shown scaled with no interpolation.
/// The timeline is paused unless `animating`, so a closed panel draws nothing.
struct PixelSceneView: View {
    enum Size {
        case panel, thumbnail

        var showsStrip: Bool { self == .panel }
        var points: CGSize {
            self == .panel ? CGSize(width: 300, height: 288) : CGSize(width: 100, height: 76)
        }
    }

    let theme: ThemeID
    let model: SceneModel
    let refill: Refill?
    let animating: Bool
    let size: Size
    let refillFinished: () -> Void

    /// Set when animation begins and cleared when it ends: view state outlives a close.
    @State private var start: Date?
    @State private var refillStart: Date?

    private struct Clocks: Equatable {
        var animating: Bool
        var hasRefill: Bool
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: SceneFrame.duration, paused: !animating)) { context in
            let step = refillStep(at: context.date)
            let finished = refill?.isFinished(step: step)
            sceneImage(frame: frame(at: context.date), step: step)
                .onChange(of: finished) { _, done in
                    if done == true { refillFinished() }
                }
        }
        .frame(width: size.points.width, height: size.points.height)
        .onChange(of: Clocks(animating: animating, hasRefill: refill != nil), initial: true) { _, clocks in
            start = clocks.animating ? (start ?? Date()) : nil
            // A refill that changes its end value keeps its clock.
            refillStart = clocks.animating && clocks.hasRefill ? (refillStart ?? Date()) : nil
        }
    }

    private func frame(at date: Date) -> Int {
        guard let start else { return SceneFrame.still }
        return SceneFrame.still + elapsedFrames(since: start, at: date)
    }

    private func refillStep(at date: Date) -> Int {
        guard let refillStart else { return 0 }
        return elapsedFrames(since: refillStart, at: date)
    }

    private func elapsedFrames(since start: Date, at date: Date) -> Int {
        Int((max(0, date.timeIntervalSince(start)) / SceneFrame.duration).rounded(.down))
    }

    /// Only the picture drains; the digits already show the new values.
    private func shownModel(step: Int) -> SceneModel {
        var shown = model
        if let refill { shown.pictureUsed = refill.pictureUsed(step: step) }
        return shown
    }

    @ViewBuilder
    private func sceneImage(frame: Int, step: Int) -> some View {
        let canvas = renderScene(theme.theme, shownModel(step: step), frame: frame, strip: size.showsStrip)
        if let image = Self.cgImage(canvas) {
            Image(decorative: image, scale: 1)
                .resizable()
                .interpolation(.none)
                .antialiased(false)
        } else {
            Color.clear
        }
    }

    private static func cgImage(_ canvas: PixelCanvas) -> CGImage? {
        guard let provider = CGDataProvider(data: Data(canvas.rgbx()) as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        return CGImage(
            width: canvas.width, height: canvas.height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: canvas.width * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

#Preview("Both themes") {
    HStack(spacing: 12) {
        ForEach(ThemeID.allCases) { theme in
            PixelSceneView(
                theme: theme, model: .sample, refill: nil, animating: true, size: .panel,
                refillFinished: {})
        }
    }
}

#Preview("Thumbnails") {
    HStack(spacing: 12) {
        ForEach(ThemeID.allCases) { theme in
            PixelSceneView(
                theme: theme, model: .sample, refill: nil, animating: false, size: .thumbnail,
                refillFinished: {})
                .clipShape(RoundedRectangle(cornerRadius: 4))
        }
    }
    .padding()
}
