import AppKit
import SwiftUI

final class RecordingPanel {
    private var panel: NSPanel?
    private let appState: AppState

    init(appState: AppState) {
        self.appState = appState
    }

    func show() {
        if panel == nil { createPanel() }
        panel?.orderFrontRegardless()
    }

    func hide() {
        panel?.orderOut(nil)
        panel = nil // Destroy so it's recreated fresh next time (resets timer)
    }

    private func createPanel() {
        let w: CGFloat = 300
        let h: CGFloat = 68

        let hostingView = NSHostingView(rootView:
            RecordingOverlay().environmentObject(appState)
        )

        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: w, height: h),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        p.titlebarAppearsTransparent = true
        p.titleVisibility = .hidden
        p.isFloatingPanel = true
        p.level = .screenSaver
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = true
        p.isMovableByWindowBackground = true
        p.contentView = hostingView

        if let screen = NSScreen.main {
            let x = (screen.frame.width - w) / 2
            let y = screen.frame.maxY - 120
            p.setFrameOrigin(NSPoint(x: x, y: y))
        }

        panel = p
    }
}
