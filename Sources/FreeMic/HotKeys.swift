import AppKit
import Carbon.HIToolbox

/// System-wide hotkeys. Carbon's need no Accessibility or Input Monitoring
/// permission. One handler serves them all: with several, whichever was added
/// last would swallow the others' keys.
final class HotKeyCenter {
    static let shared = HotKeyCenter()

    private struct HotKey {
        let keyCode: UInt32
        let modifiers: UInt32
        let action: () -> Void
        var ref: EventHotKeyRef?
    }

    private var hotKeys: [UInt32: HotKey] = [:]
    private var lastID: UInt32 = 0
    private var handler: EventHandlerRef?
    /// 4-char signature ('FrMc').
    private let signature = OSType(0x46724D63)

    /// `modifiers` are Carbon's. Returns an ID to unregister with, or nil if
    /// FreeMic already uses the combination.
    func register(keyCode: UInt32, modifiers: UInt32, action: @escaping () -> Void) -> UInt32? {
        installHandler()
        lastID += 1
        guard let ref = arm(lastID, keyCode, modifiers) else { return nil }
        hotKeys[lastID] = HotKey(keyCode: keyCode, modifiers: modifiers, action: action, ref: ref)
        return lastID
    }

    func unregister(_ id: UInt32) {
        if let ref = hotKeys.removeValue(forKey: id)?.ref { UnregisterEventHotKey(ref) }
    }

    /// Lets every key through, so a new shortcut can be typed.
    func pause() {
        for (id, key) in hotKeys {
            if let ref = key.ref { UnregisterEventHotKey(ref) }
            hotKeys[id]?.ref = nil
        }
    }

    func resume() {
        for (id, key) in hotKeys where key.ref == nil {
            hotKeys[id]?.ref = arm(id, key.keyCode, key.modifiers)
        }
    }

    private func arm(_ id: UInt32, _ keyCode: UInt32, _ modifiers: UInt32) -> EventHotKeyRef? {
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(keyCode, modifiers, EventHotKeyID(signature: signature, id: id),
                                         GetApplicationEventTarget(), 0, &ref)
        return status == noErr ? ref : nil
    }

    private func installHandler() {
        guard handler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // A bare C function pointer can't capture, so `self` travels as `userData`.
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData -> OSStatus in
            guard let userData, let event else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &id)
            let center = Unmanaged<HotKeyCenter>.fromOpaque(userData).takeUnretainedValue()
            guard let key = center.hotKeys[id.id] else { return OSStatus(eventNotHandledErr) }
            key.action()
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }
}
