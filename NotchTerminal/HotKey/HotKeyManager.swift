import Carbon.HIToolbox
import Foundation

@MainActor
final class HotKeyManager {
    private static let hotKeySignature: OSType = 0x4E54_484B // "NTHK"
    private static let defaultHotKeyID: UInt32 = 1

    private final class CallbackBox: @unchecked Sendable {
        let onTrigger: @MainActor () -> Void

        init(onTrigger: @escaping @MainActor () -> Void) {
            self.onTrigger = onTrigger
        }
    }

    private final class Registration {
        let hotKeyRef: EventHotKeyRef
        let eventHandlerRef: EventHandlerRef
        let callbackBox: CallbackBox

        init(hotKeyRef: EventHotKeyRef, eventHandlerRef: EventHandlerRef, callbackBox: CallbackBox) {
            self.hotKeyRef = hotKeyRef
            self.eventHandlerRef = eventHandlerRef
            self.callbackBox = callbackBox
        }

        deinit {
            UnregisterEventHotKey(hotKeyRef)
            RemoveEventHandler(eventHandlerRef)
        }
    }

    private var registration: Registration?
    private var storedHandler: (@MainActor () -> Void)?
    private(set) var currentShortcut: HotKeyShortcut?

    var isRegistered: Bool {
        registration != nil
    }

    /// Registers the default Control + Option + T shortcut.
    @discardableResult
    func registerDefaultHotKey(handler: @escaping @MainActor () -> Void) -> Bool {
        register(.defaultShortcut, handler: handler)
    }

    @discardableResult
    func register(
        _ shortcut: HotKeyShortcut,
        handler: @escaping @MainActor () -> Void
    ) -> Bool {
        storedHandler = handler
        return register(
            keyCode: shortcut.keyCode,
            modifiers: shortcut.modifiers,
            handler: handler
        )
    }

    @discardableResult
    func updateShortcut(_ newShortcut: HotKeyShortcut) -> Bool {
        guard let handler = storedHandler else {
            currentShortcut = newShortcut
            return false
        }

        let previous = currentShortcut
        if register(newShortcut, handler: handler) {
            return true
        }

        if let previous {
            _ = register(previous, handler: handler)
        }
        return false
    }

    func pauseForRecording() {
        registration = nil
    }

    func resumeAfterRecording() {
        guard !isRegistered,
              let shortcut = currentShortcut,
              let handler = storedHandler else {
            return
        }
        _ = register(shortcut, handler: handler)
    }

    @discardableResult
    func register(
        keyCode: UInt32,
        modifiers: UInt32,
        handler: @escaping @MainActor () -> Void
    ) -> Bool {
        unregister()
        storedHandler = handler

        let box = CallbackBox(onTrigger: handler)

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let userData = Unmanaged.passUnretained(box).toOpaque()
        var installedHandler: EventHandlerRef?
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                guard let event, let userData else {
                    return OSStatus(eventNotHandledErr)
                }

                var hotKeyID = EventHotKeyID()
                let paramStatus = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )

                guard paramStatus == noErr,
                      hotKeyID.signature == HotKeyManager.hotKeySignature,
                      hotKeyID.id == HotKeyManager.defaultHotKeyID else {
                    return OSStatus(eventNotHandledErr)
                }

                let box = Unmanaged<CallbackBox>.fromOpaque(userData).takeUnretainedValue()
                if Thread.isMainThread {
                    MainActor.assumeIsolated {
                        box.onTrigger()
                    }
                } else {
                    DispatchQueue.main.async {
                        box.onTrigger()
                    }
                }

                return noErr
            },
            1,
            &eventType,
            userData,
            &installedHandler
        )

        guard handlerStatus == noErr, let installedHandler else {
            return false
        }

        let hotKeyID = EventHotKeyID(
            signature: Self.hotKeySignature,
            id: Self.defaultHotKeyID
        )
        var registeredHotKey: EventHotKeyRef?
        let registerStatus = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &registeredHotKey
        )

        guard registerStatus == noErr, let registeredHotKey else {
            RemoveEventHandler(installedHandler)
            return false
        }

        currentShortcut = HotKeyShortcut(keyCode: keyCode, modifiers: modifiers)
        registration = Registration(
            hotKeyRef: registeredHotKey,
            eventHandlerRef: installedHandler,
            callbackBox: box
        )
        return true
    }

    func unregister() {
        registration = nil
    }
}
