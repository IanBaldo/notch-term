import AppKit
import Combine
import Foundation
import SwiftTerm

@MainActor
final class TerminalSession: ObservableObject, LocalProcessTerminalViewDelegate {
    enum State: Equatable {
        case idle
        case running
        case exited(Int32?)
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var currentTitle: String = "Notch Terminal"
    @Published private(set) var currentDirectory: String?

    let configuration: TerminalConfiguration
    let terminalView: LocalProcessTerminalView

    private(set) var hasStartedOnce = false

    init(configuration: TerminalConfiguration = .default) {
        self.configuration = configuration
        self.terminalView = LocalProcessTerminalView(
            frame: NSRect(x: 0, y: 0, width: 800, height: 440),
            font: configuration.font,
            options: configuration.terminalOptions
        )
        configureTerminalView()
    }

    var isRunning: Bool {
        state == .running || terminalView.process.running
    }

    func startIfNeeded() {
        guard !hasStartedOnce else { return }
        startShell()
    }

    func restart() {
        guard !terminalView.process.running && !terminalView.process.windingDown else {
            return
        }
        startShell()
    }

    func terminate() {
        guard terminalView.process.running else { return }
        let pid = terminalView.process.shellPid
        terminalView.terminate()
        if pid > 0 {
            // Interactive shells ignore SIGTERM; SIGHUP signals a clean terminal hangup.
            kill(pid, SIGHUP)
        }
    }

    private func startShell() {
        let shellPath = configuration.resolveDefaultShell()
        let execName = configuration.loginExecName(for: shellPath)
        let directory = configuration.initialDirectory
        let environment = configuration.buildEnvironment()

        hasStartedOnce = true
        state = .running
        currentDirectory = directory

        terminalView.startProcess(
            executable: shellPath,
            args: [],
            environment: environment,
            execName: execName,
            currentDirectory: directory
        )
    }

    private func configureTerminalView() {
        terminalView.processDelegate = self
        terminalView.nativeBackgroundColor = configuration.backgroundColor
        terminalView.nativeForegroundColor = configuration.foregroundColor
        terminalView.caretColor = configuration.caretColor
        terminalView.optionAsMetaKey = true
        terminalView.allowMouseReporting = true
    }

    // MARK: - LocalProcessTerminalViewDelegate

    func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}

    func setTerminalTitle(source: LocalProcessTerminalView, title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        currentTitle = trimmed.isEmpty ? "Notch Terminal" : trimmed
    }

    func hostCurrentDirectoryUpdate(source: SwiftTerm.TerminalView, directory: String?) {
        currentDirectory = directory
    }

    func processTerminated(source: SwiftTerm.TerminalView, exitCode: Int32?) {
        state = .exited(exitCode)
    }

    func processFailedToStart(source: SwiftTerm.TerminalView, error: LocalProcessError) {
        state = .failed(String(describing: error))
    }
}
