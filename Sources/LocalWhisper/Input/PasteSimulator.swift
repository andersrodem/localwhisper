import AppKit
import CoreGraphics

final class PasteSimulator {
    private var targetApp: NSRunningApplication?

    func saveTargetApp() {
        targetApp = NSWorkspace.shared.frontmostApplication
    }

    func pasteText(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        // Re-activate the app that was focused before recording
        if let app = targetApp {
            app.activate()
        }

        // Give the target app time to come to front, then paste
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            if AXIsProcessTrusted() {
                // CGEvent approach (fastest)
                let src = CGEventSource(stateID: .combinedSessionState)
                let down = CGEvent(keyboardEventSource: src, virtualKey: 9, keyDown: true)
                down?.flags = .maskCommand
                let up = CGEvent(keyboardEventSource: src, virtualKey: 9, keyDown: false)
                up?.flags = .maskCommand
                down?.post(tap: .cghidEventTap)
                up?.post(tap: .cghidEventTap)
            } else {
                // AppleScript fallback (uses System Events' own Accessibility grant)
                let script = NSAppleScript(source: """
                    tell application "System Events" to keystroke "v" using command down
                """)
                script?.executeAndReturnError(nil)
            }
        }
    }
}
