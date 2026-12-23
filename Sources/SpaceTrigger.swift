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
    // system-defined event instead of keyDown/keyUp. macOS also changes the volume unless the
    // event tap below removes the key first.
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
    private var activateObserver: NSObjectProtocol?
    private var volumeTap: CFMachPort?
    private var volumeTapSource: CFRunLoopSource?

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
        // Returning from System Settings is when the Accessibility permission may have changed.
        activateObserver = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification,
                                                                  object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.updateVolumeTap() }
        }
        updateVolumeTap()
    }

    // Shows the macOS prompt, which links to Privacy & Security > Accessibility.
    static func requestVolumeKeyPermission() {
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }

    // A local monitor sees Volume Up only as macOS acts on it. An event tap sees it earlier and can
    // drop it, so there is no volume change or popup. It needs the Accessibility permission; without
    // it the local monitor still takes the photo. The tap receives media keys only, never typing.
    private func updateVolumeTap() {
        if !AXIsProcessTrusted() { removeVolumeTap() }
        else if let volumeTap { CGEvent.tapEnable(tap: volumeTap, enable: true) }
        else {
            let callback: CGEventTapCallBack = { _, type, event, info in
                let pass = Unmanaged.passUnretained(event)
                guard let info else { return pass }
                let trigger = Unmanaged<SpaceTrigger>.fromOpaque(info).takeUnretainedValue()
                // The tap's source is on the main run loop, so this already runs on the main thread.
                let consumed = MainActor.assumeIsolated { trigger.tapConsumes(type, event) }
                return consumed ? nil : pass
            }
            if let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                           eventsOfInterest: CGEventMask(1) << CGEventMask(NSEvent.EventType.systemDefined.rawValue),
                                           callback: callback, userInfo: Unmanaged.passUnretained(self).toOpaque()) {
                let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
                CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
                volumeTap = tap; volumeTapSource = source
            }
        }
        model?.volumeKeyBlocked = volumeTap != nil
    }

    private func removeVolumeTap() {
        if let volumeTapSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), volumeTapSource, .commonModes) }
        if let volumeTap { CFMachPortInvalidate(volumeTap) }
        volumeTap = nil; volumeTapSource = nil
    }

    private func tapConsumes(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            // macOS switches off a tap that answers too slowly. Turn it back on, or drop it if permission is gone.
            updateVolumeTap()
            return false
        }
        guard let event = NSEvent(cgEvent: event), Self.press(from: event) != nil else { return false }
        return handle(event) == nil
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
        // Deferred so the event tap answers macOS at once, however long the action takes.
        if fire { Task { @MainActor in model.triggerManualAction() } }
        // Consume to prevent an additional focused-button action. After review,
        // a separate key release and press is required to start the next photo.
        return nil
    }

    deinit {
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let deactivateObserver { NotificationCenter.default.removeObserver(deactivateObserver) }
        if let activateObserver { NotificationCenter.default.removeObserver(activateObserver) }
        if let volumeTapSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), volumeTapSource, .commonModes) }
        if let volumeTap { CFMachPortInvalidate(volumeTap) }
    }
}
