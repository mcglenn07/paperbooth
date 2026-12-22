import AppKit

// One physical press produces at most one trigger, even if it is held across
// the end of a countdown. A fresh key-down is required after losing focus.
struct SpacePressGate {
    private(set) var isDown = false
    mutating func press(isRepeat: Bool) -> Bool {
        let fire = !isDown && !isRepeat
        isDown = true
        return fire
    }
    mutating func release() { isDown = false }
}

@MainActor
final class SpaceTrigger {
    // Space, plus the keys presentation clickers send for next/back:
    // Right/Left Arrow, Down/Up Arrow and Page Down/Page Up. Any of them takes the photo.
    nonisolated static let triggerKeyCodes: Set<UInt16> = [49, 124, 123, 125, 126, 121, 116]

    // Bluetooth selfie remotes send the Volume Up media key, which AppKit delivers as a
    // system-defined event instead of keyDown/keyUp. macOS still changes the volume.
    struct Press: Equatable {
        let isDown: Bool
        let isRepeat: Bool
    }

    nonisolated static func press(from event: NSEvent) -> Press? {
        switch event.type {
        case .keyDown, .keyUp:
            guard triggerKeyCodes.contains(event.keyCode) else { return nil }
            return Press(isDown: event.type == .keyDown, isRepeat: event.type == .keyDown && event.isARepeat)
        case .systemDefined:
            // Subtype 8 is a media key: key code in the high word, 0xA (down) or 0xB (up), repeat in bit 0.
            guard event.subtype.rawValue == 8, (event.data1 >> 16) & 0xFFFF == 0 else { return nil }
            let state = (event.data1 >> 8) & 0xFF
            guard state == 0xA || state == 0xB else { return nil }
            return Press(isDown: state == 0xA, isRepeat: event.data1 & 1 == 1)
        default:
            return nil
        }
    }

    weak var model: BoothModel?
    private var monitor: Any?
    private var deactivateObserver: NSObjectProtocol?
    private var gate = SpacePressGate()
    private var consumedPress = false

    func install() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .systemDefined]) { [weak self] event in
            guard let self else { return event }
            return self.handle(event)
        }
        deactivateObserver = NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification,
                                                                    object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.gate.release(); self?.consumedPress = false }
        }
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        guard let press = Self.press(from: event) else { return event }
        if !press.isDown {
            let consumed = consumedPress
            gate.release()
            consumedPress = false
            return consumed ? nil : event
        }
        guard let model, model.manualMode, NSApp.isActive,
              event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty,
              !model.showSettings, model.discardAction == nil, model.error == nil,
              NSApp.modalWindow == nil, let window = NSApp.keyWindow,
              window.attachedSheet == nil,
              (window is GuestWindow || window.title == "Paperbooth"),
              // Volume Up never types, so a remote works even while a text field has the cursor.
              event.type == .systemDefined ||
              !(window.firstResponder is NSTextView || window.firstResponder is NSTextField) else {
            // Remember that this press began outside capture controls; don't turn
            // its auto-repeat into a shutter if focus moves while it is held.
            _ = gate.press(isRepeat: press.isRepeat)
            return event
        }
        let fire = gate.press(isRepeat: press.isRepeat)
        consumedPress = true
        if fire { model.triggerManualAction() }
        // Consume to prevent an additional focused-button action. After review,
        // a separate key release and press is required to start the next photo.
        return nil
    }

    deinit {
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let deactivateObserver { NotificationCenter.default.removeObserver(deactivateObserver) }
    }
}
