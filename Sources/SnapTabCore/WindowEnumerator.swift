import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

public struct WindowEnumerator: Sendable {
    public init() {}

    private struct CandidateWindow {
        let id: UInt32
        let pid: pid_t
        let appName: String
        let cgTitle: String
        let isOnScreen: Bool
    }

    public func fetchWindows() -> [WindowRecord] {
        // Intentionally not using .optionOnScreenOnly: that flag only returns windows on the
        // currently visible Space, which hides every other app while a full-screen app is active.
        let options: CGWindowListOption = [.excludeDesktopElements]
        guard let rawList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        let currentPID = ProcessInfo.processInfo.processIdentifier
        var appCache: [pid_t: NSRunningApplication?] = [:]
        var candidates: [CandidateWindow] = []
        candidates.reserveCapacity(16)
        var onScreenCountByPID: [pid_t: Int] = [:]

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

            let cgTitle = (info[kCGWindowName as String] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

            let isOnScreen = (info[kCGWindowIsOnscreen as String] as? Bool) ?? false
            if isOnScreen {
                onScreenCountByPID[pidNumber, default: 0] += 1
            }

            candidates.append(
                CandidateWindow(
                    id: windowID,
                    pid: pidNumber,
                    appName: appName,
                    cgTitle: cgTitle,
                    isOnScreen: isOnScreen
                )
            )
        }

        let trusted = AXIsProcessTrusted()
        var axTitlesCache: [pid_t: [String]] = [:]
        var axTitleIndexByPID: [pid_t: Int] = [:]
        var emittedTotalByPID: [pid_t: Int] = [:]
        var emittedOffScreenByPID: [pid_t: Int] = [:]
        var results: [WindowRecord] = []
        results.reserveCapacity(candidates.count)

        for candidate in candidates {
            let pid = candidate.pid

            let axTitles: [String]
            if let cached = axTitlesCache[pid] {
                axTitles = cached
            } else if trusted {
                let fetched = Self.fetchAXWindowTitles(for: pid)
                axTitlesCache[pid] = fetched
                axTitles = fetched
            } else {
                axTitles = []
            }

            // Filter out hidden/off-screen or extra helper windows that CGWindowListCopyWindowInfo
            // returns (e.g. Finder desktop/dialog backing windows).
            if candidate.isOnScreen {
                if trusted && !axTitles.isEmpty && emittedTotalByPID[pid, default: 0] >= axTitles.count {
                    continue
                }
            } else {
                let onScreenCount = onScreenCountByPID[pid, default: 0]
                let emittedOffScreen = emittedOffScreenByPID[pid, default: 0]
                if onScreenCount > 0 {
                    // App is on the current Space: only include off-screen windows if AX confirms
                    // there are additional real windows beyond the on-screen ones.
                    let allowedOffScreen = trusted ? max(0, axTitles.count - onScreenCount) : 0
                    guard emittedOffScreen < allowedOffScreen else {
                        continue
                    }
                } else {
                    // App is on another Space (e.g., when user is in a full-screen app):
                    // macOS Accessibility often returns 0 windows for apps on inactive Spaces,
                    // so always allow at least 1 window per app on another Space.
                    let allowedOffScreen = trusted ? max(1, axTitles.count) : 1
                    guard emittedOffScreen < allowedOffScreen else {
                        continue
                    }
                }
                emittedOffScreenByPID[pid, default: 0] += 1
            }

            var title = candidate.cgTitle
            if title.isEmpty {
                let idx = axTitleIndexByPID[pid, default: 0]
                if idx < axTitles.count {
                    title = axTitles[idx]
                    axTitleIndexByPID[pid] = idx + 1
                }
            }

            emittedTotalByPID[pid, default: 0] += 1
            results.append(
                WindowRecord(
                    id: candidate.id,
                    appName: candidate.appName,
                    title: title,
                    pid: pid,
                    isMinimized: false
                )
            )
        }

        // Ensure the frontmost application's windows always come first so Cmd+Tab
        // consistently highlights the next app (index 1) even from a full-screen Space.
        if let frontmostPID = NSWorkspace.shared.frontmostApplication?.processIdentifier {
            let frontWindows = results.filter { $0.pid == frontmostPID }
            if !frontWindows.isEmpty {
                let otherWindows = results.filter { $0.pid != frontmostPID }
                return frontWindows + otherWindows
            }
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
            var subroleRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(window, kAXSubroleAttribute as CFString, &subroleRef) == .success,
                  let subrole = subroleRef as? String,
                  subrole == kAXStandardWindowSubrole
            else {
                continue
            }

            var sizeRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeRef) == .success,
               let axValue = sizeRef,
               CFGetTypeID(axValue) == AXValueGetTypeID()
            {
                var size = CGSize.zero
                if AXValueGetValue(axValue as! AXValue, .cgSize, &size),
                   (size.width < 100 || size.height < 100)
                {
                    continue
                }
            }

            var titleRef: CFTypeRef?
            let title: String
            if AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &titleRef) == .success,
               let rawTitle = titleRef as? String
            {
                title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            } else {
                title = ""
            }
            if title.isEmpty {
                continue
            }
            titles.append(title)
        }
        return titles
    }
}
