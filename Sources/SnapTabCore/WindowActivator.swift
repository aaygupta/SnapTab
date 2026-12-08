import AppKit
import ApplicationServices
import Foundation

public struct WindowActivator: Sendable {
    public init() {}

    @MainActor
    public func activate(_ record: WindowRecord) {
        guard let app = NSRunningApplication(processIdentifier: record.pid) else {
            return
        }

        if app.isHidden {
            app.unhide()
        }

        if #available(macOS 14.0, *) {
            app.activate()
        } else {
            app.activate(options: [.activateIgnoringOtherApps])
        }

        raiseWindowViaAccessibility(record)
    }

    private func raiseWindowViaAccessibility(_ record: WindowRecord) {
        guard AXIsProcessTrusted() else { return }

        let appElement = AXUIElementCreateApplication(record.pid)
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &value)
        guard status == .success, let axWindows = value as? [AXUIElement], !axWindows.isEmpty else {
            return
        }

        let targetWindow: AXUIElement?
        if !record.title.isEmpty {
            targetWindow = axWindows.first { window in
                var titleRef: CFTypeRef?
                guard AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &titleRef) == .success,
                      let title = titleRef as? String
                else {
                    return false
                }
                return title.trimmingCharacters(in: .whitespacesAndNewlines) == record.title
            } ?? axWindows.first
        } else {
            targetWindow = axWindows.first
        }

        guard let window = targetWindow else { return }

        var minimizedRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, kAXMinimizedAttribute as CFString, &minimizedRef) == .success,
           let isMinimized = minimizedRef as? Bool, isMinimized
        {
            AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        }

        AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
        AXUIElementPerformAction(window, kAXRaiseAction as CFString)
    }
}
