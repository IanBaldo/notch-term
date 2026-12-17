import AppKit
import Carbon.HIToolbox
import Foundation
import SwiftTerm
import Testing
@testable import NotchTerminal

@Suite("NotchTerminal Tests")
@MainActor
struct NotchTerminalTests {
    @Test("Notch layout centers on notch with window top at bottom of notch")
    func notchLayout() {
        let screenFrame = NSRect(x: 0, y: 0, width: 1512, height: 982)
        let visibleFrame = NSRect(x: 0, y: 0, width: 1512, height: 944)
        let leftAux = NSRect(x: 0, y: 944, width: 650, height: 38)
        let rightAux = NSRect(x: 862, y: 944, width: 650, height: 38)

        let metrics = ScreenMetrics(
            screenFrame: screenFrame,
            visibleFrame: visibleFrame,
            safeAreaInsetsTop: 38,
            auxiliaryTopLeftArea: leftAux,
            auxiliaryTopRightArea: rightAux
        )

        let contentSize = CGSize(width: 800, height: 440)
        let layout = WindowController.computeLayout(
            contentSize: contentSize,
            screenMetrics: metrics
        )

        #expect(layout.hasNotch)
        #expect(layout.topInset == 0)
        #expect(layout.notchWidth == 212)
        #expect(layout.frame.width == 800)
        #expect(layout.frame.height == 440)
        #expect(layout.frame.midX == 756)
        #expect(layout.frame.maxY == screenFrame.maxY - 38)
    }

    @Test("No-notch fallback centers at top of visible area")
    func noNotchFallbackLayout() {
        let screenFrame = NSRect(x: 0, y: 0, width: 1920, height: 1080)
        let visibleFrame = NSRect(x: 0, y: 0, width: 1920, height: 1055)

        let metrics = ScreenMetrics(
            screenFrame: screenFrame,
            visibleFrame: visibleFrame,
            safeAreaInsetsTop: 0,
            auxiliaryTopLeftArea: nil,
            auxiliaryTopRightArea: nil
        )

        let contentSize = CGSize(width: 800, height: 440)
        let layout = WindowController.computeLayout(
            contentSize: contentSize,
            screenMetrics: metrics
        )

        #expect(!layout.hasNotch)
        #expect(layout.topInset == 0)
        #expect(layout.frame.width == 800)
        #expect(layout.frame.height == 440)
        #expect(layout.frame.midX == screenFrame.midX)
        #expect(layout.frame.maxY == visibleFrame.maxY - WindowController.fallbackTopMargin)
    }

    @Test("Layout clamps cleanly to smaller display visible frame")
    func compactScreenClamping() {
        let screenFrame = NSRect(x: 0, y: 0, width: 700, height: 420)
        let visibleFrame = NSRect(x: 0, y: 0, width: 700, height: 395)

        let metrics = ScreenMetrics(
            screenFrame: screenFrame,
            visibleFrame: visibleFrame,
            safeAreaInsetsTop: 0,
            auxiliaryTopLeftArea: nil,
            auxiliaryTopRightArea: nil
        )

        let layout = WindowController.computeLayout(
            contentSize: CGSize(width: 800, height: 440),
            screenMetrics: metrics
        )

        #expect(layout.frame.width <= visibleFrame.width)
        #expect(layout.frame.height <= visibleFrame.height)
        #expect(layout.frame.minX >= visibleFrame.minX)
        #expect(layout.frame.maxX <= visibleFrame.maxX)
    }

    @Test("Terminal configuration resolves shell, login exec name, home directory, and environment")
    func terminalConfigurationDefaults() {
        let config = TerminalConfiguration.default
        let shell = config.resolveDefaultShell(environment: ["SHELL": "/bin/zsh"])

        #expect(shell == "/bin/zsh")
        #expect(config.loginExecName(for: "/bin/zsh") == "-zsh")
        #expect(config.initialDirectory == FileManager.default.homeDirectoryForCurrentUser.path)

        let env = config.buildEnvironment(base: ["PATH": "/usr/bin:/bin", "TERM_SESSION_ID": "abc"])
        #expect(env.contains("TERM=xterm-256color"))
        #expect(env.contains("COLORTERM=truecolor"))
        #expect(env.contains("PATH=/usr/bin:/bin"))
        #expect(!env.contains(where: { $0.hasPrefix("TERM_SESSION_ID=") }))
    }

    @Test("WindowController starts hidden without starting shell, then reuses panel and session across toggles")
    func windowAndSessionLifecycle() {
        _ = NSApplication.shared
        let suiteName = "notchterm.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let controller = WindowController(settings: AppSettings(defaults: defaults))
        defer { controller.terminateSession() }

        #expect(!controller.isVisible)
        #expect(!controller.session.hasStartedOnce)
        #expect(controller.session.state == .idle)

        let initialWindowCount = NSApp.windows.count
        let terminalViewRef = ObjectIdentifier(controller.session.terminalView)

        for _ in 0..<10 {
            controller.show(animated: false)
            #expect(controller.isVisible)
            #expect(controller.session.hasStartedOnce)
            #expect(ObjectIdentifier(controller.session.terminalView) == terminalViewRef)

            controller.hide(animated: false)
            #expect(!controller.isVisible)
        }

        #expect(NSApp.windows.count == initialWindowCount)
    }

    @Test("Floating panel supports key focus for terminal input and stays visible on deactivate")
    func floatingPanelKeyAndFocusBehavior() {
        _ = NSApplication.shared
        let suiteName = "notchterm.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let controller = WindowController(settings: AppSettings(defaults: defaults))
        controller.show(animated: false)
        defer {
            controller.hide(animated: false)
            controller.terminateSession()
        }

        let panel = NSApp.windows.first { $0 is FloatingPanel }
        #expect(panel != nil)
        #expect(panel?.canBecomeKey == true)
        #expect(panel?.canBecomeMain == false)
        #expect(panel?.hidesOnDeactivate == false)
        #expect(panel?.level == .statusBar)
    }

    @Test("TerminalSession starts interactive shell and handles termination")
    func terminalSessionStartsAndTerminates() async throws {
        _ = NSApplication.shared
        let session = TerminalSession()
        #expect(!session.hasStartedOnce)

        session.startIfNeeded()
        #expect(session.hasStartedOnce)
        #expect(session.isRunning)

        // Allow the shell process to emit its initial output / become ready.
        try await Task.sleep(for: .milliseconds(250))
        #expect(session.isRunning)

        session.terminate()

        // Wait up to 2 seconds for termination callback.
        for _ in 0..<40 {
            if !session.isRunning {
                break
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(!session.isRunning)
    }

    @Test("Terminal executes commands and preserves working directory across hide and reopen")
    func terminalPreservesDirectoryAcrossHideAndReopen() async throws {
        _ = NSApplication.shared
        let suiteName = "notchterm.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let controller = WindowController(settings: AppSettings(defaults: defaults))
        controller.show(animated: false)
        defer {
            controller.hide(animated: false)
            controller.terminateSession()
        }

        let terminalView = controller.session.terminalView
        // Wait briefly for the shell prompt to initialize.
        try await Task.sleep(for: .milliseconds(400))

        terminalView.send(data: Array("cd /tmp && echo __NOTCHTERM_DIR__$(pwd)\n".utf8)[...])
        var sawTmp = false
        for _ in 0..<40 {
            let text = String(data: terminalView.getBufferAsData(kind: .active, encoding: .utf8), encoding: .utf8) ?? ""
            if text.contains("__NOTCHTERM_DIR__/tmp") || text.contains("__NOTCHTERM_DIR__/private/tmp") {
                sawTmp = true
                break
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(sawTmp)

        controller.hide(animated: false)
        #expect(!controller.isVisible)
        #expect(controller.session.isRunning)

        controller.show(animated: false)
        #expect(controller.isVisible)

        terminalView.send(data: Array("echo __STILL_HERE__$(pwd)\n".utf8)[...])
        var preservedTmp = false
        for _ in 0..<40 {
            let text = String(data: terminalView.getBufferAsData(kind: .active, encoding: .utf8), encoding: .utf8) ?? ""
            if text.contains("__STILL_HERE__/tmp") || text.contains("__STILL_HERE__/private/tmp") {
                preservedTmp = true
                break
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(preservedTmp)
    }

    @Test("Terminal dimensions adapt when resized")
    func terminalResizesDimensions() {
        _ = NSApplication.shared
        let session = TerminalSession()
        let terminalView = session.terminalView

        terminalView.frame = NSRect(x: 0, y: 0, width: 800, height: 440)
        let initial = terminalView.terminalDimensions

        terminalView.setFrameSize(NSSize(width: 480, height: 260))
        let smaller = terminalView.terminalDimensions

        #expect(smaller.cols < initial.cols)
        #expect(smaller.rows < initial.rows)
    }

    @Test("HotKeyManager registers and unregisters Control + Option + T")
    func hotKeyRegistrationLifecycle() {
        let manager = HotKeyManager()
        #expect(!manager.isRegistered)

        let registered = manager.registerDefaultHotKey {}
        #expect(registered)
        #expect(manager.isRegistered)

        let reregistered = manager.registerDefaultHotKey {}
        #expect(reregistered)
        #expect(manager.isRegistered)

        manager.unregister()
        #expect(!manager.isRegistered)
    }

    @Test("ElasticPanelShape stretches center first, expands sides, overshoots, and settles")
    func elasticPanelShapePhases() {
        let padding: CGFloat = 16
        let settledWidth: CGFloat = 800
        let settledHeight: CGFloat = 440
        let rect = CGRect(
            x: 0,
            y: 0,
            width: settledWidth + (padding * 2),
            height: settledHeight + padding
        )

        func bounds(at progress: CGFloat) -> CGRect {
            ElasticPanelShape(
                progress: progress,
                hasNotch: true,
                topInset: 0,
                notchWidth: 200,
                edgePadding: padding
            ).path(in: rect).boundingRect
        }

        let closed = bounds(at: 0)
        let stretched = bounds(at: 0.15)
        let expanded = bounds(at: 0.55)
        let overshot = bounds(at: 1.05)
        let settled = bounds(at: 1.0)

        // Anchored at notch width when closed.
        #expect(abs(closed.width - 200) < 1)

        // Phase 1: center stretches downward significantly before sides expand.
        #expect(stretched.height > closed.height + 100)
        #expect(stretched.width < 220)

        // Phase 2: sides expand horizontally.
        #expect(expanded.width > 500)
        #expect(expanded.width < settledWidth)

        // Phase 3: overshoot subtly exceeds settled dimensions, then settles cleanly.
        #expect(overshot.width > settledWidth)
        #expect(overshot.height > settledHeight)
        #expect(abs(settled.width - settledWidth) < 0.5)
        #expect(abs(settled.height - settledHeight) < 0.5)
        #expect(abs(settled.midX - rect.midX) < 0.5)
    }

    @Test("ElasticAnimation spring curve overshoots subtly and settles cleanly")
    func elasticAnimationCurvesAndPhases() async throws {
        #expect(ElasticAnimation.sampleOpeningProgress(at: 0) == 0)
        #expect(ElasticAnimation.sampleOpeningProgress(at: 1) == 1)

        let samples = stride(from: 0.0, through: 1.0, by: 0.02).map {
            ElasticAnimation.sampleOpeningProgress(at: $0)
        }
        let peak = samples.max() ?? 0
        #expect(peak > 1.01)
        #expect(peak < 1.08)

        #expect(ElasticAnimation.sampleClosingProgress(at: 0) == 1)
        #expect(ElasticAnimation.sampleClosingProgress(at: 1) == 0)

        let animation = ElasticAnimation()
        #expect(animation.phase == .closed)

        var readyCalled = false
        var openCompleted = false
        animation.open(
            animated: true,
            onReadyForFocus: { readyCalled = true },
            onCompleted: { openCompleted = true }
        )

        #expect(animation.phase == .stretching)

        for _ in 0..<120 {
            if openCompleted { break }
            try await Task.sleep(for: .milliseconds(15))
        }

        #expect(readyCalled)
        #expect(openCompleted)
        #expect(animation.phase == .settled)
        #expect(animation.progress == 1)
        #expect(animation.contentOpacity == 1)

        var closeCompleted = false
        animation.close(animated: true) {
            closeCompleted = true
        }

        for _ in 0..<80 {
            if closeCompleted { break }
            try await Task.sleep(for: .milliseconds(15))
        }

        #expect(closeCompleted)
        #expect(animation.phase == .closed)
        #expect(animation.progress == 0)
        #expect(animation.contentOpacity == 0)
    }

    @Test("Window size presets keep columns on small and double dimensions on large")
    func windowSizePresets() {
        let small = WindowSizePreset.small.contentSize
        let medium = WindowSizePreset.medium.contentSize
        let large = WindowSizePreset.large.contentSize

        #expect(small.width == medium.width)
        #expect(small.height < medium.height)
        #expect(large.width == medium.width * 2)
        #expect(large.height == medium.height * 2)
    }

    @Test("AppSettings persists size preset and custom shortcut")
    func appSettingsPersistence() {
        let suiteName = "notchterm.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(defaults: defaults)
        #expect(settings.sizePreset == .medium)
        #expect(settings.shortcut == .defaultShortcut)

        let customShortcut = HotKeyShortcut(
            keyCode: UInt32(kVK_Space),
            modifiers: UInt32(controlKey | cmdKey)
        )
        settings.sizePreset = .small
        settings.shortcut = customShortcut

        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.sizePreset == .small)
        #expect(reloaded.shortcut == customShortcut)
        #expect(customShortcut.displayString == "⌃ ⌘ Space")
    }

    @Test("HotKeyManager updates shortcut and supports pause/resume during recording")
    func hotKeyUpdateAndPauseResume() {
        let manager = HotKeyManager()
        #expect(manager.register(.defaultShortcut) {})
        #expect(manager.currentShortcut == .defaultShortcut)

        manager.pauseForRecording()
        #expect(!manager.isRegistered)

        manager.resumeAfterRecording()
        #expect(manager.isRegistered)
        #expect(manager.currentShortcut == .defaultShortcut)

        let updated = HotKeyShortcut(
            keyCode: UInt32(kVK_ANSI_K),
            modifiers: UInt32(controlKey | optionKey)
        )
        #expect(manager.updateShortcut(updated))
        #expect(manager.isRegistered)
        #expect(manager.currentShortcut == updated)

        manager.unregister()
    }
}
