import AppKit
import Carbon

final class HotkeyManager {
    private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
    private var handlerRef: EventHandlerRef?

    private let onToggle: (String?) -> Void  // language code
    private let onCancel: () -> Void

    // Hotkey IDs
    static let englishID: UInt32 = 1
    static let norwegianID: UInt32 = 2
    static let escapeID: UInt32 = 3

    init(onToggle: @escaping (String?) -> Void, onCancel: @escaping () -> Void) {
        self.onToggle = onToggle
        self.onCancel = onCancel
    }

    func registerAll() {
        unregisterAll()

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let ctx = Unmanaged.passRetained(
            HotkeyContext(onToggle: onToggle, onCancel: onCancel)
        ).toOpaque()

        InstallEventHandler(
            GetApplicationEventTarget(),
            hotkeyCallback,
            1, &eventType, ctx, &handlerRef
        )

        // Option+Space → English
        register(id: Self.englishID, keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey))

        // Option+Shift+Space → Norwegian
        register(id: Self.norwegianID, keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey | shiftKey))

        // Also try F5 without modifiers (works if "Use F1-F12 as standard function keys" is on)
        register(id: 4, keyCode: UInt32(kVK_F5), modifiers: 0)
    }

    func registerEscape() {
        guard hotKeyRefs[Self.escapeID] == nil else { return }
        register(id: Self.escapeID, keyCode: UInt32(kVK_Escape), modifiers: 0)
    }

    func unregisterEscape() {
        if let ref = hotKeyRefs.removeValue(forKey: Self.escapeID) {
            UnregisterEventHotKey(ref)
        }
    }

    func unregisterAll() {
        for (_, ref) in hotKeyRefs { UnregisterEventHotKey(ref) }
        hotKeyRefs.removeAll()
        if let ref = handlerRef { RemoveEventHandler(ref); handlerRef = nil }
    }

    private func register(id: UInt32, keyCode: UInt32, modifiers: UInt32) {
        let hotKeyID = EventHotKeyID(signature: OSType(0x4C575052), id: id)
        var ref: EventHotKeyRef?
        RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref)
        if let ref { hotKeyRefs[id] = ref }
    }
}

// MARK: - Carbon callback

private final class HotkeyContext {
    let onToggle: (String?) -> Void
    let onCancel: () -> Void
    init(onToggle: @escaping (String?) -> Void, onCancel: @escaping () -> Void) {
        self.onToggle = onToggle
        self.onCancel = onCancel
    }
}

private func hotkeyCallback(
    _ nextHandler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let userData, let event else { return OSStatus(eventNotHandledErr) }
    let ctx = Unmanaged<HotkeyContext>.fromOpaque(userData).takeUnretainedValue()

    var hotKeyID = EventHotKeyID()
    GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID
    )

    switch hotKeyID.id {
    case HotkeyManager.englishID:    ctx.onToggle("en")
    case HotkeyManager.norwegianID:  ctx.onToggle("no")
    case 4:                          ctx.onToggle("no")  // F5 also Norwegian
    case HotkeyManager.escapeID:     ctx.onCancel()
    default: break
    }

    return noErr
}
