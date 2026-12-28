import Carbon
import ChronoCore
import Foundation
import Observation

private let kChronoHotKeySignature: OSType = 0x4348_524E // 'CHRN'
private let kChronoHotKeyID: UInt32 = 1

private let chronoHotKeyEventHandler: EventHandlerUPP = { _, event, userData in
    guard let event, let userData else {
        return OSStatus(eventNotHandledErr)
    }

    var receivedID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &receivedID
    )
    guard status == noErr else {
        return status
    }

    guard receivedID.signature == kChronoHotKeySignature,
          receivedID.id == kChronoHotKeyID else {
        return OSStatus(eventNotHandledErr)
    }

    let service = Unmanaged<GlobalHotkeyService>.fromOpaque(userData).takeUnretainedValue()
    Task { @MainActor [weak service] in
        service?.handleHotKeyPressed()
    }
    return noErr
}

@MainActor
@Observable
final class GlobalHotkeyService {
    @ObservationIgnored
    var onTrigger: (() -> Void)?

    private(set) var statusError: String?

    @ObservationIgnored
    private var hotKeyRef: EventHotKeyRef?

    @ObservationIgnored
    private var eventHandlerRef: EventHandlerRef?

    func update(enabled: Bool, shortcut: HotkeyShortcut) {
        unregisterHotKey()
        statusError = nil

        guard enabled else {
            return
        }

        guard HotkeyFormatter.isValid(shortcut) else {
            statusError = "Shortcut requires ⌘, ⌥, or ⌃."
            return
        }

        guard installEventHandlerIfNeeded() else {
            return
        }

        let hotKeyID = EventHotKeyID(
            signature: kChronoHotKeySignature,
            id: kChronoHotKeyID
        )
        var newHotKeyRef: EventHotKeyRef?
        let status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.modifiers & HotkeyModifiers.supportedMask,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &newHotKeyRef
        )

        guard status == noErr else {
            hotKeyRef = nil
            statusError = "Could not register \(HotkeyFormatter.displayString(for: shortcut)) (error \(status)). It may be in use by another app."
            return
        }

        hotKeyRef = newHotKeyRef
    }

    /// Unregisters the hotkey and removes the Carbon event handler.
    /// Call explicitly on app termination (not from a nonisolated `deinit`).
    func unregister() {
        unregisterHotKey()
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
        statusError = nil
    }

    fileprivate func handleHotKeyPressed() {
        guard hotKeyRef != nil else { return }
        onTrigger?()
    }

    private func unregisterHotKey() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
    }

    private func installEventHandlerIfNeeded() -> Bool {
        guard eventHandlerRef == nil else {
            return true
        }

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        var newHandlerRef: EventHandlerRef?
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            chronoHotKeyEventHandler,
            1,
            &eventSpec,
            Unmanaged.passUnretained(self).toOpaque(),
            &newHandlerRef
        )

        guard status == noErr else {
            eventHandlerRef = nil
            statusError = "Could not install global hotkey handler (error \(status))."
            return false
        }

        eventHandlerRef = newHandlerRef
        return true
    }
}
