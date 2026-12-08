import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

public struct WindowEnumerator: Sendable {
    public init() {}

    public func fetchWindows() -> [WindowRecord] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let rawList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        let currentPID = ProcessInfo.processInfo.processIdentifier
        var appCache: [pid_t: NSRunningApplication?] = [:]
        var axTitlesCache: [pid_t: [String]] = [:]
        var axTitleIndexByPID: [pid_t: Int] = [:]
        var results: [WindowRecord] = []
        results.reserveCapacity(16)

        for info in rawList {
            guard
                let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                let pidNumber = info[kCGWindowOwnerPID as String] as? Int32,
                pidNumber != currentPID,
                let windowID = info[kCGWindowNumber as String] as? UInt32
            else {
                continue
            }

            if let alpha = info[kCGWindowAlpha as String] as? Double, alpha <= 0 {
                continue
            }

            if let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
               let width = boundsDict["Width"] as? Double,
               let height = boundsDict["Height"] as? Double,
               (width < 50 || height < 50)
            {
                continue
            }

            let app: NSRunningApplication?
            if let cached = appCache[pidNumber] {
                app = cached
            } else {
                let resolved = NSRunningApplication(processIdentifier: pidNumber)
                appCache[pidNumber] = resolved
                app = resolved
            }

            guard let runningApp = app, runningApp.activationPolicy == .regular else {
                continue
            }

            let appName = runningApp.localizedName
                ?? (info[kCGWindowOwnerName as String] as? String)
                ?? "Unknown"

            var title = (info[kCGWindowName as String] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

            if title.isEmpty {
                let axTitles: [String]
                if let cached = axTitlesCache[pidNumber] {
                    axTitles = cached
                } else {
                    let fetched = Self.fetchAXWindowTitles(for: pidNumber)
                    axTitlesCache[pidNumber] = fetched
                    axTitles = fetched
                }

                let idx = axTitleIndexByPID[pidNumber, default: 0]
                if idx < axTitles.count {
                    title = axTitles[idx]
                    axTitleIndexByPID[pidNumber] = idx + 1
                }
            }

            results.append(
                WindowRecord(
                    id: windowID,
                    appName: appName,
                    title: title,
                    pid: pidNumber,
                    isMinimized: false
                )
            )
        }

        return results
    }

    private static func fetchAXWindowTitles(for pid: pid_t) -> [String] {
        guard AXIsProcessTrusted() else { return [] }
        let appElement = AXUIElementCreateApplication(pid)
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &value)
        guard status == .success, let axWindows = value as? [AXUIElement] else {
            return []
        }

        var titles: [String] = []
        titles.reserveCapacity(axWindows.count)
        for window in axWindows {
            var titleRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &titleRef) == .success,
               let title = titleRef as? String
            {
                let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    titles.append(trimmed)
                }
            }
        }
        return titles
    }
}
