import AppKit
import SwiftUI

/// Reports whether the hosting window is on screen. A `MenuBarExtra` window is reused,
/// so view lifetime says nothing about being open; occlusion does.
struct WindowVisibility: NSViewRepresentable {
    init(isVisible: Binding<Bool>) {
        _isVisible = isVisible
    }

    @Binding private var isVisible: Bool

    func makeNSView(context: Context) -> OcclusionView {
        let view = OcclusionView()
        view.report = $isVisible
        return view
    }

    func updateNSView(_ view: OcclusionView, context: Context) {
        view.report = $isVisible
    }

    final class OcclusionView: NSView {
        var report: Binding<Bool>?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(
                self, name: NSWindow.didChangeOcclusionStateNotification, object: nil)
            if let window {
                NotificationCenter.default.addObserver(
                    self, selector: #selector(occlusionChanged),
                    name: NSWindow.didChangeOcclusionStateNotification, object: window)
            }
            publish()
        }

        @objc private func occlusionChanged(_ notification: Notification) {
            publish()
        }

        /// Not during a view update: SwiftUI forbids state changes there.
        private func publish() {
            let visible = window?.occlusionState.contains(.visible) ?? false
            Task { @MainActor [weak self] in
                guard let binding = self?.report, binding.wrappedValue != visible else { return }
                binding.wrappedValue = visible
            }
        }
    }
}
