import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController {
    private let settings: AppSettings
    private let recorder: ShortcutRecorderModel
    private var window: NSWindow?

    init(settings: AppSettings, recorder: ShortcutRecorderModel) {
        self.settings = settings
        self.recorder = recorder
    }

    func show() {
        let window = ensureWindow()
        if !window.isVisible {
            window.center()
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    private func ensureWindow() -> NSWindow {
        if let window {
            return window
        }

        let rootView = SettingsView(
            settings: settings,
            recorder: recorder
        )
        let hostingController = NSHostingController(rootView: rootView)

        let window = NSWindow(contentViewController: hostingController)
        window.title = "Notch Terminal Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.level = .floating

        self.window = window
        return window
    }
}
