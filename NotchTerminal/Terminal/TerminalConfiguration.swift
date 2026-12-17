import AppKit
import Darwin
import Foundation
import SwiftTerm

struct TerminalConfiguration: Sendable {
    static let `default` = TerminalConfiguration()

    let termName: String
    let fontSize: CGFloat
    let scrollbackLines: Int
    let cursorStyle: CursorStyle

    init(
        termName: String = "xterm-256color",
        fontSize: CGFloat = 13.5,
        scrollbackLines: Int = 5_000,
        cursorStyle: CursorStyle = .blinkBlock
    ) {
        self.termName = termName
        self.fontSize = fontSize
        self.scrollbackLines = scrollbackLines
        self.cursorStyle = cursorStyle
    }

    @MainActor
    var font: NSFont {
        NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
    }

    @MainActor
    var backgroundColor: NSColor {
        .black
    }

    @MainActor
    var foregroundColor: NSColor {
        NSColor(calibratedRed: 0.93, green: 0.94, blue: 0.96, alpha: 1.0)
    }

    @MainActor
    var caretColor: NSColor {
        NSColor(calibratedRed: 0.88, green: 0.91, blue: 0.95, alpha: 1.0)
    }

    var terminalOptions: TerminalOptions {
        TerminalOptions(
            termName: termName,
            cursorStyle: cursorStyle,
            scrollback: scrollbackLines
        )
    }

    var initialDirectory: String {
        FileManager.default.homeDirectoryForCurrentUser.path
    }

    func resolveDefaultShell(
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> String {
        if let envShell = environment["SHELL"],
           !envShell.isEmpty,
           FileManager.default.isExecutableFile(atPath: envShell) {
            return envShell
        }

        if let passwd = getpwuid(getuid()),
           let cShell = passwd.pointee.pw_shell {
            let passwdShell = String(cString: cShell)
            if !passwdShell.isEmpty,
               FileManager.default.isExecutableFile(atPath: passwdShell) {
                return passwdShell
            }
        }

        return "/bin/zsh"
    }

    func loginExecName(for shellPath: String) -> String {
        let binaryName = (shellPath as NSString).lastPathComponent
        return "-\(binaryName.isEmpty ? "zsh" : binaryName)"
    }

    func buildEnvironment(
        base: [String: String] = ProcessInfo.processInfo.environment
    ) -> [String] {
        var env = base
        env["TERM"] = termName
        env["COLORTERM"] = "truecolor"
        if env["LANG"] == nil {
            env["LANG"] = "en_US.UTF-8"
        }
        if env["HOME"] == nil {
            env["HOME"] = initialDirectory
        }
        env.removeValue(forKey: "TERM_SESSION_ID")
        return env.map { "\($0.key)=\($0.value)" }.sorted()
    }
}
