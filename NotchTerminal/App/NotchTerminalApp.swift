import AppKit
import SwiftUI

@main
struct NotchTerminalApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("Notch Terminal", systemImage: "terminal") {
            MenuBarMenuView(
                settings: appDelegate.settings,
                onToggle: { appDelegate.toggleTerminal() },
                onOpenSettings: { appDelegate.openSettings() },
                onQuit: { NSApp.terminate(nil) }
            )
        }

        Settings {
            SettingsView(
                settings: appDelegate.settings,
                recorder: appDelegate.shortcutRecorder
            )
        }
    }
}

private struct MenuBarMenuView: View {
    @ObservedObject var settings: AppSettings
    let onToggle: () -> Void
    let onOpenSettings: () -> Void
    let onQuit: () -> Void

    var body: some View {
        Button("Toggle Terminal (\(settings.shortcut.compactDisplayString))") {
            onToggle()
        }

        Button("Settings…") {
            onOpenSettings()
        }
        .keyboardShortcut(",", modifiers: .command)

        Divider()

        Button("Quit Notch Terminal") {
            onQuit()
        }
        .keyboardShortcut("q", modifiers: .command)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let settings = AppSettings()
    let hotKeyManager = HotKeyManager()
    private(set) lazy var shortcutRecorder = ShortcutRecorderModel(
        settings: settings,
        hotKeyManager: hotKeyManager
    )
    private(set) lazy var windowController = WindowController(settings: settings)
    private lazy var settingsWindowController = SettingsWindowController(
        settings: settings,
        recorder: shortcutRecorder
    )

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        windowController.onOpenSettings = { [weak self] in
            self?.openSettings()
        }

        settings.onSizePresetChanged = { [weak self] _ in
            self?.windowController.refreshLayoutIfVisible()
        }

        let registered = hotKeyManager.register(settings.shortcut) { [weak self] in
            self?.windowController.toggle()
        }
        if !registered && settings.shortcut != .defaultShortcut {
            if hotKeyManager.register(.defaultShortcut, handler: { [weak self] in
                self?.windowController.toggle()
            }) {
                settings.shortcut = .defaultShortcut
            }
        }
    }

    func toggleTerminal() {
        windowController.toggle()
    }

    func openSettings() {
        settingsWindowController.show()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeyManager.unregister()
        windowController.terminateSession()
    }
}
