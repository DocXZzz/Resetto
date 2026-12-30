import AppKit
import SwiftUI

/// Reports whether the hosting window is on screen, and how much room that screen has.
/// A `MenuBarExtra` window is reused, so view lifetime says nothing about being open;
/// occlusion does.
struct WindowVisibility: NSViewRepresentable {
    init(isVisible: Binding<Bool>, visibleFrame: Binding<CGRect?>) {
        _isVisible = isVisible
        _visibleFrame = visibleFrame
    }

    @Binding private var isVisible: Bool
    @Binding private var visibleFrame: CGRect?

    func makeNSView(context: Context) -> OcclusionView {
        let view = OcclusionView()
        view.report = $isVisible
        view.reportFrame = $visibleFrame
        return view
    }

    func updateNSView(_ view: OcclusionView, context: Context) {
        view.report = $isVisible
        view.reportFrame = $visibleFrame
    }

    final class OcclusionView: NSView {
        var report: Binding<Bool>?
        var reportFrame: Binding<CGRect?>?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            if let window {
                // The panel is dark in light mode too; `preferredColorScheme` is not reliable here.
                window.appearance = NSAppearance(named: .darkAqua)
                for name in [NSWindow.didChangeOcclusionStateNotification, NSWindow.didChangeScreenNotification] {
                    NotificationCenter.default.addObserver(
                        self, selector: #selector(windowChanged), name: name, object: window)
                }
                NotificationCenter.default.addObserver(
                    self, selector: #selector(windowChanged),
                    name: NSApplication.didChangeScreenParametersNotification, object: nil)
            }
            publish()
        }

        @objc private func windowChanged(_ notification: Notification) {
            publish()
        }

        /// Not during a view update: SwiftUI forbids state changes there.
        private func publish() {
            let visible = window?.occlusionState.contains(.visible) ?? false
            // The screen can still be unknown at first.
            let frame = window?.screen?.visibleFrame
            Task { @MainActor [weak self] in
                if let binding = self?.report, binding.wrappedValue != visible {
                    binding.wrappedValue = visible
                }
                if let frame, let binding = self?.reportFrame, binding.wrappedValue != frame {
                    binding.wrappedValue = frame
                }
            }
        }
    }
}
