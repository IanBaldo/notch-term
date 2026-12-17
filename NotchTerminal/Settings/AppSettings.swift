import AppKit
import Carbon.HIToolbox
import Combine
import Foundation

enum WindowSizePreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case small
    case medium
    case large

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .small:
            return "Small"
        case .medium:
            return "Medium (Default)"
        case .large:
            return "Large"
        }
    }

    var subtitle: String {
        switch self {
        case .small:
            return "800 × 260 pt · Fewer rows, same columns"
        case .medium:
            return "800 × 440 pt · Balanced default"
        case .large:
            return "1600 × 880 pt · Double size (clamped to screen)"
        }
    }

    var contentSize: CGSize {
        switch self {
        case .small:
            return CGSize(width: 800, height: 260)
        case .medium:
            return CGSize(width: 800, height: 440)
        case .large:
            return CGSize(width: 1600, height: 880)
        }
    }
}

struct HotKeyShortcut: Equatable, Codable, Sendable {
    let keyCode: UInt32
    let modifiers: UInt32

    static let defaultShortcut = HotKeyShortcut(
        keyCode: UInt32(kVK_ANSI_T),
        modifiers: UInt32(controlKey | optionKey)
    )

    init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        // Require at least one primary command/control/option modifier for global hotkeys.
        let hasPrimaryModifier = flags.contains(.control)
            || flags.contains(.option)
            || flags.contains(.command)
        guard hasPrimaryModifier else {
            return nil
        }

        // Ignore standalone modifier key presses.
        let modifierKeyCodes: Set<UInt16> = [54, 55, 56, 57, 58, 59, 60, 61, 62, 63]
        guard !modifierKeyCodes.contains(event.keyCode) else {
            return nil
        }

        var carbonModifiers: UInt32 = 0
        if flags.contains(.control) { carbonModifiers |= UInt32(controlKey) }
        if flags.contains(.option) { carbonModifiers |= UInt32(optionKey) }
        if flags.contains(.shift) { carbonModifiers |= UInt32(shiftKey) }
        if flags.contains(.command) { carbonModifiers |= UInt32(cmdKey) }

        self.keyCode = UInt32(event.keyCode)
        self.modifiers = carbonModifiers
    }

    var displayString: String {
        var parts: [String] = []
        if modifiers & UInt32(controlKey) != 0 { parts.append("⌃") }
        if modifiers & UInt32(optionKey) != 0 { parts.append("⌥") }
        if modifiers & UInt32(shiftKey) != 0 { parts.append("⇧") }
        if modifiers & UInt32(cmdKey) != 0 { parts.append("⌘") }
        parts.append(Self.keyName(for: keyCode))
        return parts.joined(separator: " ")
    }

    var compactDisplayString: String {
        displayString.replacingOccurrences(of: " ", with: "")
    }

    static func keyName(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_Space: return "Space"
        case kVK_Return: return "Return"
        case kVK_Tab: return "Tab"
        case kVK_Delete: return "Delete"
        case kVK_Escape: return "Esc"
        case kVK_ANSI_Grave: return "`"
        case kVK_ANSI_Minus: return "-"
        case kVK_ANSI_Equal: return "="
        case kVK_ANSI_LeftBracket: return "["
        case kVK_ANSI_RightBracket: return "]"
        case kVK_ANSI_Backslash: return "\\"
        case kVK_ANSI_Semicolon: return ";"
        case kVK_ANSI_Quote: return "'"
        case kVK_ANSI_Comma: return ","
        case kVK_ANSI_Period: return "."
        case kVK_ANSI_Slash: return "/"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        default: return "Key(\(keyCode))"
        }
    }
}

@MainActor
final class AppSettings: ObservableObject {
    private static let sizePresetKey = "notchTerminal.windowSizePreset"
    private static let shortcutKey = "notchTerminal.hotKeyShortcut"

    private let defaults: UserDefaults

    @Published var sizePreset: WindowSizePreset {
        didSet {
            defaults.set(sizePreset.rawValue, forKey: Self.sizePresetKey)
            onSizePresetChanged?(sizePreset)
        }
    }

    @Published var shortcut: HotKeyShortcut {
        didSet {
            if let encoded = try? JSONEncoder().encode(shortcut) {
                defaults.set(encoded, forKey: Self.shortcutKey)
            }
        }
    }

    var onSizePresetChanged: ((WindowSizePreset) -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let rawSize = defaults.string(forKey: Self.sizePresetKey),
           let preset = WindowSizePreset(rawValue: rawSize) {
            self.sizePreset = preset
        } else {
            self.sizePreset = .medium
        }

        if let data = defaults.data(forKey: Self.shortcutKey),
           let decoded = try? JSONDecoder().decode(HotKeyShortcut.self, from: data) {
            self.shortcut = decoded
        } else {
            self.shortcut = .defaultShortcut
        }
    }
}
