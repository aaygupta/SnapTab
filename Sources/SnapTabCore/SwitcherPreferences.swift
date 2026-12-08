import Foundation

public enum SwitcherModifier: Sendable, Equatable {
    case command
    case option
}

public enum SwitcherScope: String, CaseIterable, Sendable, Equatable {
    case appMainWindows
    case activeAppWindows
    case allWindows

    public var displayName: String {
        switch self {
        case .appMainWindows:
            return "One Window per App"
        case .activeAppWindows:
            return "Active App Windows"
        case .allWindows:
            return "All Windows"
        }
    }
}

public enum WindowFilter {
    public static func filter(
        _ windows: [WindowRecord],
        scope: SwitcherScope,
        activePID: pid_t? = nil
    ) -> [WindowRecord] {
        guard !windows.isEmpty else { return [] }

        switch scope {
        case .allWindows:
            return windows

        case .appMainWindows:
            var seenPIDs: Set<pid_t> = []
            var result: [WindowRecord] = []
            result.reserveCapacity(windows.count)
            for window in windows {
                if seenPIDs.insert(window.pid).inserted {
                    result.append(window)
                }
            }
            return result

        case .activeAppWindows:
            let targetPID = activePID ?? windows.first?.pid
            guard let targetPID else { return [] }
            return windows.filter { $0.pid == targetPID }
        }
    }
}

public final class SwitcherPreferences: @unchecked Sendable {
    private let defaults: UserDefaults

    private enum Keys {
        static let cmdTabEnabled = "SnapTab.cmdTabEnabled"
        static let altTabEnabled = "SnapTab.altTabEnabled"
        static let cmdTabScope = "SnapTab.cmdTabScope"
        static let altTabScope = "SnapTab.altTabScope"
        static let showMenuBarIcon = "SnapTab.showMenuBarIcon"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Keys.cmdTabEnabled: true,
            Keys.altTabEnabled: true,
            Keys.cmdTabScope: SwitcherScope.appMainWindows.rawValue,
            Keys.altTabScope: SwitcherScope.activeAppWindows.rawValue,
            Keys.showMenuBarIcon: true,
        ])
    }

    public var showMenuBarIcon: Bool {
        get { defaults.bool(forKey: Keys.showMenuBarIcon) }
        set { defaults.set(newValue, forKey: Keys.showMenuBarIcon) }
    }

    public var isCmdTabEnabled: Bool {
        get { defaults.bool(forKey: Keys.cmdTabEnabled) }
        set { defaults.set(newValue, forKey: Keys.cmdTabEnabled) }
    }

    public var isAltTabEnabled: Bool {
        get { defaults.bool(forKey: Keys.altTabEnabled) }
        set { defaults.set(newValue, forKey: Keys.altTabEnabled) }
    }

    public var cmdTabScope: SwitcherScope {
        get {
            guard let raw = defaults.string(forKey: Keys.cmdTabScope),
                  let scope = SwitcherScope(rawValue: raw)
            else {
                return .appMainWindows
            }
            return scope
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.cmdTabScope)
        }
    }

    public var altTabScope: SwitcherScope {
        get {
            guard let raw = defaults.string(forKey: Keys.altTabScope),
                  let scope = SwitcherScope(rawValue: raw)
            else {
                return .activeAppWindows
            }
            return scope
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.altTabScope)
        }
    }

    public func isEnabled(for modifier: SwitcherModifier) -> Bool {
        switch modifier {
        case .command: return isCmdTabEnabled
        case .option: return isAltTabEnabled
        }
    }

    public func scope(for modifier: SwitcherModifier) -> SwitcherScope {
        switch modifier {
        case .command: return cmdTabScope
        case .option: return altTabScope
        }
    }
}
