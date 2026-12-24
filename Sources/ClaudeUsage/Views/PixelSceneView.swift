import AppKit
import SwiftUI
import UsageCore

/// The pixel scene. A closed panel draws nothing: the timer runs only while `animating`.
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

    var body: some View {
        SceneLayer(scene: self).frame(width: size.points.width, height: size.points.height)
    }
}

/// Frames go straight to a layer: as SwiftUI state, each one would lay out the whole panel again.
private struct SceneLayer: NSViewRepresentable {
    let scene: PixelSceneView

    func makeNSView(context: Context) -> SceneNSView { SceneNSView() }

    func updateNSView(_ view: SceneNSView, context: Context) { view.update(scene) }

    static func dismantleNSView(_ view: SceneNSView, coordinator: ()) { view.stop() }
}

private final class SceneNSView: NSView {
    private var scene: PixelSceneView?
    private var timer: Timer?
    /// Set when animation begins and cleared when it ends: the view outlives a close.
    private var start: Date?
    private var refillStart: Date?
    private var finished: Bool?

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        layer?.magnificationFilter = .nearest
        layer?.minificationFilter = .nearest
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    /// Clicks and tooltips belong to the SwiftUI views around the picture.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func update(_ scene: PixelSceneView) {
        self.scene = scene
        let now = Date()
        start = scene.animating ? (start ?? now) : nil
        // A refill that changes its end value keeps its clock.
        refillStart = scene.animating && scene.refill != nil ? (refillStart ?? now) : nil
        if refillStart == nil { finished = nil }
        if !scene.animating {
            stop()
        } else if timer == nil {
            let timer = Timer(timeInterval: SceneFrame.duration, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
            // Common modes: the scene keeps moving while Settings scrolls.
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }
        show(at: now)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        let now = Date()
        show(at: now)
        let done = scene?.refill?.isFinished(step: elapsedFrames(since: refillStart, at: now))
        defer { finished = done }
        if done == true, finished != true { scene?.refillFinished() }
    }

    private func show(at now: Date) {
        guard let scene else { return }
        var model = scene.model
        // Only the picture drains; the digits already show the new values.
        if let refill = scene.refill {
            model.pictureUsed = refill.pictureUsed(step: elapsedFrames(since: refillStart, at: now))
        }
        let frame = SceneFrame.still + elapsedFrames(since: start, at: now)
        layer?.contents = cgImage(renderScene(scene.theme.theme, model, frame: frame, strip: scene.size.showsStrip))
    }

    private func elapsedFrames(since start: Date?, at now: Date) -> Int {
        guard let start else { return 0 }
        return Int((max(0, now.timeIntervalSince(start)) / SceneFrame.duration).rounded(.down))
    }

    private func cgImage(_ canvas: PixelCanvas) -> CGImage? {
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

#Preview("All themes") {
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
