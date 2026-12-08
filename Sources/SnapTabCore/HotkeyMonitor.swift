import ApplicationServices
import CoreGraphics
import Foundation

@MainActor
public protocol HotkeyMonitorDelegate: AnyObject {
    var isSwitcherVisible: Bool { get }
    var activeModifier: SwitcherModifier? { get }
    func hotkeyDidTriggerTab(modifier: SwitcherModifier, reverse: Bool)
    func hotkeyDidReleaseModifier()
    func hotkeyDidPressEscape()
    func hotkeyDidPressConfirm()
    func hotkeyDidPressArrow(down: Bool)
    func hotkeyDidPressQuickSelect(index: Int)
}

@MainActor
public final class HotkeyMonitor {
    public weak var delegate: HotkeyMonitorDelegate?
    public let preferences: SwitcherPreferences

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    public var isRunning: Bool {
        eventTap != nil
    }

    public init(preferences: SwitcherPreferences) {
        self.preferences = preferences
    }

    public static func isAccessibilityTrusted(prompt: Bool = false) -> Bool {
        let key = "AXTrustedCheckOptionPrompt" as CFString
        let options = [key: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    @discardableResult
    public func start() -> Bool {
        guard eventTap == nil else { return true }

        let eventMask =
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.flagsChanged.rawValue)

        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(eventMask),
            callback: { _, type, event, refcon in
                guard let refcon else {
                    return Unmanaged.passUnretained(event)
                }
                let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(refcon).takeUnretainedValue()
                let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
                let flags = event.flags
                let shouldSwallow = MainActor.assumeIsolated {
                    monitor.handleEvent(type: type, keyCode: keyCode, flags: flags)
                }
                return shouldSwallow ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: userInfo
        ) else {
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.eventTap = tap
        self.runLoopSource = source
        return true
    }

    public func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let source = runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            }
            CFMachPortInvalidate(tap)
        }
        eventTap = nil
        runLoopSource = nil
    }

    private func handleEvent(type: CGEventType, keyCode: Int64, flags: CGEventFlags) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return false
        }

        guard let delegate else {
            return false
        }

        if type == .flagsChanged {
            if delegate.isSwitcherVisible, let active = delegate.activeModifier {
                let stillHeld: Bool
                switch active {
                case .command:
                    stillHeld = flags.contains(.maskCommand)
                case .option:
                    stillHeld = flags.contains(.maskAlternate)
                }
                if !stillHeld {
                    delegate.hotkeyDidReleaseModifier()
                }
            }
            return false
        }

        if type == .keyDown {
            let hasCmd = flags.contains(.maskCommand)
            let hasAlt = flags.contains(.maskAlternate)
            let hasCtrl = flags.contains(.maskControl)
            let hasShift = flags.contains(.maskShift)

            // Tab key (keyCode 48)
            if keyCode == 48 && !hasCtrl {
                if hasCmd && !hasAlt && preferences.isCmdTabEnabled {
                    delegate.hotkeyDidTriggerTab(modifier: .command, reverse: hasShift)
                    return true
                }
                if hasAlt && !hasCmd && preferences.isAltTabEnabled {
                    delegate.hotkeyDidTriggerTab(modifier: .option, reverse: hasShift)
                    return true
                }
            }

            if delegate.isSwitcherVisible {
                switch keyCode {
                case 53: // Escape
                    delegate.hotkeyDidPressEscape()
                    return true
                case 36, 76: // Return / Enter
                    delegate.hotkeyDidPressConfirm()
                    return true
                case 125: // Down Arrow
                    delegate.hotkeyDidPressArrow(down: true)
                    return true
                case 126: // Up Arrow
                    delegate.hotkeyDidPressArrow(down: false)
                    return true
                case 18: delegate.hotkeyDidPressQuickSelect(index: 0); return true // 1
                case 19: delegate.hotkeyDidPressQuickSelect(index: 1); return true // 2
                case 20: delegate.hotkeyDidPressQuickSelect(index: 2); return true // 3
                case 21: delegate.hotkeyDidPressQuickSelect(index: 3); return true // 4
                case 23: delegate.hotkeyDidPressQuickSelect(index: 4); return true // 5
                case 22: delegate.hotkeyDidPressQuickSelect(index: 5); return true // 6
                case 26: delegate.hotkeyDidPressQuickSelect(index: 6); return true // 7
                case 28: delegate.hotkeyDidPressQuickSelect(index: 7); return true // 8
                case 25: delegate.hotkeyDidPressQuickSelect(index: 8); return true // 9
                default:
                    break
                }
            }
        }

        return false
    }
}
