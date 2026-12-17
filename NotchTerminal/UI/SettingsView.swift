import AppKit
import Carbon.HIToolbox
import Combine
import SwiftUI

@MainActor
final class ShortcutRecorderModel: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var errorMessage: String?

    private let settings: AppSettings
    private let hotKeyManager: HotKeyManager
    private var keyMonitor: Any?

    init(settings: AppSettings, hotKeyManager: HotKeyManager) {
        self.settings = settings
        self.hotKeyManager = hotKeyManager
    }

    func toggleRecording() {
        if isRecording {
            cancelRecording()
        } else {
            beginRecording()
        }
    }

    func beginRecording() {
        errorMessage = nil
        isRecording = true
        hotKeyManager.pauseForRecording()

        removeMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            MainActor.assumeIsolated {
                self?.handleRecordedKey(event)
            }
            return nil
        }
    }

    func cancelRecording() {
        removeMonitor()
        isRecording = false
        hotKeyManager.resumeAfterRecording()
    }

    func resetToDefaultShortcut() {
        if isRecording {
            removeMonitor()
            isRecording = false
        }

        if hotKeyManager.updateShortcut(.defaultShortcut) {
            settings.shortcut = .defaultShortcut
            errorMessage = nil
        } else {
            errorMessage = "Could not restore default shortcut \(HotKeyShortcut.defaultShortcut.displayString)."
        }
    }

    private func handleRecordedKey(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        if Int(event.keyCode) == kVK_Escape && flags.isEmpty {
            cancelRecording()
            return
        }

        guard let shortcut = HotKeyShortcut(event: event) else {
            errorMessage = "Shortcut must include Control, Option, or Command."
            return
        }

        removeMonitor()
        isRecording = false

        if hotKeyManager.updateShortcut(shortcut) {
            settings.shortcut = shortcut
            errorMessage = nil
        } else {
            errorMessage = "Could not register \(shortcut.displayString). It may be reserved by macOS."
        }
    }

    private func removeMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }
}

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var recorder: ShortcutRecorderModel

    var body: some View {
        Form {
            Section("Window Size") {
                Picker("Size", selection: $settings.sizePreset) {
                    ForEach(WindowSizePreset.allCases) { preset in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.displayName)
                            Text(preset.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .tag(preset)
                    }
                }
                .pickerStyle(.radioGroup)
            }

            Section("Global Shortcut") {
                HStack(spacing: 12) {
                    Text("Toggle Terminal")
                    Spacer()

                    Text(recorder.isRecording ? "Type shortcut…" : settings.shortcut.displayString)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(recorder.isRecording ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.14))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(recorder.isRecording ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: 1)
                        )

                    Button(recorder.isRecording ? "Cancel" : "Record") {
                        recorder.toggleRecording()
                    }
                    .controlSize(.small)

                    if settings.shortcut != .defaultShortcut {
                        Button("Reset") {
                            recorder.resetToDefaultShortcut()
                        }
                        .controlSize(.small)
                    }
                }

                Text("Include Control (⌃), Option (⌥), or Command (⌘) plus a key. Press Esc to cancel.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if let errorMessage = recorder.errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            NSApp.activate()
        }
        .onDisappear {
            if recorder.isRecording {
                recorder.cancelRecording()
            }
        }
    }
}
