import AppKit
import SwiftUI

struct ScreenMetrics: Sendable {
    let screenFrame: NSRect
    let visibleFrame: NSRect
    let safeAreaInsetsTop: CGFloat
    let auxiliaryTopLeftArea: NSRect?
    let auxiliaryTopRightArea: NSRect?

    @MainActor
    init(screen: NSScreen) {
        self.screenFrame = screen.frame
        self.visibleFrame = screen.visibleFrame
        self.safeAreaInsetsTop = screen.safeAreaInsets.top
        self.auxiliaryTopLeftArea = screen.auxiliaryTopLeftArea
        self.auxiliaryTopRightArea = screen.auxiliaryTopRightArea
    }

    init(
        screenFrame: NSRect,
        visibleFrame: NSRect,
        safeAreaInsetsTop: CGFloat,
        auxiliaryTopLeftArea: NSRect?,
        auxiliaryTopRightArea: NSRect?
    ) {
        self.screenFrame = screenFrame
        self.visibleFrame = visibleFrame
        self.safeAreaInsetsTop = safeAreaInsetsTop
        self.auxiliaryTopLeftArea = auxiliaryTopLeftArea
        self.auxiliaryTopRightArea = auxiliaryTopRightArea
    }
}

struct WindowLayout: Equatable, Sendable {
    let frame: NSRect
    let hasNotch: Bool
    let topInset: CGFloat
    let notchWidth: CGFloat
}

final class FloatingPanel: NSPanel {
    var onOpenSettings: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.type == .keyDown,
           event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           event.charactersIgnoringModifiers == "," {
            onOpenSettings?()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
final class WindowController {
    static let defaultContentSize = WindowSizePreset.medium.contentSize
    static let fallbackTopMargin: CGFloat = 8
    static let screenEdgeMargin: CGFloat = 16
    static let overshootPadding: CGFloat = 16

    let session: TerminalSession
    let animation: ElasticAnimation
    let settings: AppSettings

    var onOpenSettings: (() -> Void)?

    private var panel: FloatingPanel?
    private var hostingView: NSHostingView<ContentView>?
    private var previousApplication: NSRunningApplication?
    private var visibilityGeneration: UInt64 = 0
    private(set) var isPresented = false

    var isVisible: Bool {
        isPresented && (panel?.isVisible ?? false)
    }

    var currentFrame: NSRect? {
        panel?.frame
    }

    init(
        session: TerminalSession? = nil,
        animation: ElasticAnimation? = nil,
        settings: AppSettings? = nil
    ) {
        self.session = session ?? TerminalSession()
        self.animation = animation ?? ElasticAnimation()
        self.settings = settings ?? AppSettings()
        _ = ensurePanel()
    }

    func show(on screen: NSScreen? = nil, animated: Bool = true) {
        let targetScreen = screen ?? NSScreen.main ?? NSScreen.screens.first
        guard let targetScreen else { return }

        let currentPID = ProcessInfo.processInfo.processIdentifier
        if let frontmost = NSWorkspace.shared.frontmostApplication,
           frontmost.processIdentifier != currentPID {
            previousApplication = frontmost
        }

        session.startIfNeeded()

        let metrics = ScreenMetrics(screen: targetScreen)
        let layout = Self.computeLayout(
            contentSize: settings.sizePreset.contentSize,
            screenMetrics: metrics
        )

        let panel = ensurePanel()
        hostingView?.rootView = ContentView(
            session: session,
            animation: animation,
            topInset: layout.topInset,
            hasNotch: layout.hasNotch,
            notchWidth: layout.notchWidth,
            edgePadding: Self.overshootPadding
        )
        panel.setFrame(Self.panelFrame(for: layout.frame), display: true)

        visibilityGeneration &+= 1
        let expectedGeneration = visibilityGeneration
        isPresented = true

        panel.alphaValue = 1
        panel.orderFrontRegardless()

        animation.open(
            animated: animated,
            onReadyForFocus: { [weak self, weak panel] in
                guard let self,
                      let panel,
                      self.visibilityGeneration == expectedGeneration,
                      self.isPresented else { return }
                panel.makeKeyAndOrderFront(nil)
                NSApp.activate()
                self.focusTerminal(in: panel)
            }
        )
    }

    func hide(animated: Bool = true) {
        guard let panel else {
            isPresented = false
            return
        }

        let shouldRestoreFocus = NSApp.isActive
        let appToRestore = previousApplication
        previousApplication = nil

        visibilityGeneration &+= 1
        let expectedGeneration = visibilityGeneration
        isPresented = false

        if shouldRestoreFocus, let appToRestore, !appToRestore.isTerminated {
            appToRestore.activate()
        }

        animation.close(animated: animated) { [weak self, weak panel] in
            guard let self,
                  let panel,
                  self.visibilityGeneration == expectedGeneration,
                  !self.isPresented else { return }
            panel.orderOut(nil)
        }
    }

    func toggle() {
        if isPresented {
            hide()
        } else {
            show()
        }
    }

    func refreshLayoutIfVisible(animated: Bool = true) {
        guard isPresented, let panel else { return }
        let targetScreen = panel.screen ?? NSScreen.main ?? NSScreen.screens.first
        guard let targetScreen else { return }

        let layout = Self.computeLayout(
            contentSize: settings.sizePreset.contentSize,
            screenMetrics: ScreenMetrics(screen: targetScreen)
        )
        hostingView?.rootView = ContentView(
            session: session,
            animation: animation,
            topInset: layout.topInset,
            hasNotch: layout.hasNotch,
            notchWidth: layout.notchWidth,
            edgePadding: Self.overshootPadding
        )
        panel.setFrame(Self.panelFrame(for: layout.frame), display: true, animate: animated)
    }

    func terminateSession() {
        session.terminate()
    }

    static func panelFrame(for settledFrame: NSRect) -> NSRect {
        NSRect(
            x: settledFrame.minX - overshootPadding,
            y: settledFrame.minY - overshootPadding,
            width: settledFrame.width + (overshootPadding * 2),
            height: settledFrame.height + overshootPadding
        )
    }

    static func computeLayout(
        contentSize: CGSize = defaultContentSize,
        screenMetrics: ScreenMetrics
    ) -> WindowLayout {
        let hasNotch = detectNotch(in: screenMetrics)
        let topInset: CGFloat = 0

        let anchorCenterX: CGFloat
        let notchWidth: CGFloat
        if hasNotch,
           let left = screenMetrics.auxiliaryTopLeftArea,
           let right = screenMetrics.auxiliaryTopRightArea {
            anchorCenterX = (left.maxX + right.minX) / 2.0
            notchWidth = right.minX - left.maxX
        } else {
            anchorCenterX = screenMetrics.screenFrame.midX
            notchWidth = 0
        }

        let maxVisibleWidth = max(320, screenMetrics.visibleFrame.width - (screenEdgeMargin * 2))
        let width = min(contentSize.width, maxVisibleWidth)

        let anchorTopY = hasNotch
            ? (screenMetrics.screenFrame.maxY - screenMetrics.safeAreaInsetsTop)
            : (screenMetrics.visibleFrame.maxY - fallbackTopMargin)

        let maxContentHeight = max(160, anchorTopY - screenMetrics.visibleFrame.minY - screenEdgeMargin)
        let contentHeight = min(contentSize.height, maxContentHeight)
        let totalHeight = contentHeight

        let rawX = anchorCenterX - (width / 2.0)
        let clampedX = min(
            max(rawX, screenMetrics.visibleFrame.minX),
            max(screenMetrics.visibleFrame.minX, screenMetrics.visibleFrame.maxX - width)
        )

        let y = anchorTopY - totalHeight

        let frame = NSRect(x: round(clampedX), y: round(y), width: round(width), height: round(totalHeight))
        return WindowLayout(
            frame: frame,
            hasNotch: hasNotch,
            topInset: topInset,
            notchWidth: round(notchWidth)
        )
    }

    private static func detectNotch(in metrics: ScreenMetrics) -> Bool {
        guard metrics.safeAreaInsetsTop > 0,
              let left = metrics.auxiliaryTopLeftArea,
              let right = metrics.auxiliaryTopRightArea else {
            return false
        }
        return !left.isEmpty && !right.isEmpty && right.minX > left.maxX
    }

    private func focusTerminal(in panel: FloatingPanel) {
        let terminalView = session.terminalView
        panel.makeFirstResponder(terminalView)

        DispatchQueue.main.async { [weak panel, weak terminalView] in
            guard let panel, let terminalView, panel.isVisible else { return }
            if panel.firstResponder !== terminalView {
                panel.makeFirstResponder(terminalView)
            }
        }
    }

    private func ensurePanel() -> FloatingPanel {
        if let panel {
            return panel
        }

        let initialFrame = NSRect(origin: .zero, size: settings.sizePreset.contentSize)
        let panel = FloatingPanel(
            contentRect: Self.panelFrame(for: initialFrame),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.isReleasedWhenClosed = false
        panel.onOpenSettings = { [weak self] in
            self?.onOpenSettings?()
        }

        let rootView = ContentView(
            session: session,
            animation: animation,
            topInset: 0,
            hasNotch: false,
            notchWidth: 0,
            edgePadding: Self.overshootPadding
        )
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = Self.panelFrame(for: initialFrame)
        hostingView.autoresizingMask = [.width, .height]
        panel.contentView = hostingView

        self.panel = panel
        self.hostingView = hostingView
        return panel
    }
}
