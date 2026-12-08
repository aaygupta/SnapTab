import AppKit
import Foundation

@MainActor
public final class SwitcherController: HotkeyMonitorDelegate {
    private let preferences: SwitcherPreferences
    private let enumerator: WindowEnumerator
    private let activator: WindowActivator
    private let panel: SwitcherPanel

    private var cycle = WindowCycle(windows: [])
    public private(set) var isSwitcherVisible: Bool = false
    public private(set) var activeModifier: SwitcherModifier?

    public init(
        preferences: SwitcherPreferences = SwitcherPreferences(),
        enumerator: WindowEnumerator = WindowEnumerator(),
        activator: WindowActivator = WindowActivator(),
        panel: SwitcherPanel = SwitcherPanel()
    ) {
        self.preferences = preferences
        self.enumerator = enumerator
        self.activator = activator
        self.panel = panel

        self.panel.onSelectIndex = { [weak self] index in
            guard let self else { return }
            self.cycle.select(index: index)
            self.commitSelection()
        }

        self.panel.onHoverIndex = { [weak self] index in
            guard let self, self.isSwitcherVisible else { return }
            self.cycle.select(index: index)
            self.panel.updateSelection(selectedIndex: self.cycle.selectedIndex)
        }
    }

    public func hotkeyDidTriggerTab(modifier: SwitcherModifier, reverse: Bool) {
        if !isSwitcherVisible {
            let allWindows = enumerator.fetchWindows()
            let scope = preferences.scope(for: modifier)
            let activeApp = NSWorkspace.shared.frontmostApplication
            let windows = WindowFilter.filter(
                allWindows,
                scope: scope,
                activePID: activeApp?.processIdentifier
            )
            guard !windows.isEmpty else { return }

            cycle = WindowCycle(windows: windows)
            if windows.count > 1 {
                if reverse {
                    cycle.retreat()
                } else {
                    cycle.advance()
                }
            }

            activeModifier = modifier
            isSwitcherVisible = true
            let header = Self.headerTitle(
                modifier: modifier,
                scope: scope,
                activeAppName: activeApp?.localizedName
            )
            panel.update(cycle: cycle, headerTitle: header)
            panel.orderFrontRegardless()
        } else {
            if reverse {
                cycle.retreat()
            } else {
                cycle.advance()
            }
            panel.updateSelection(selectedIndex: cycle.selectedIndex)
        }
    }

    public func hotkeyDidReleaseModifier() {
        commitSelection()
    }

    public func hotkeyDidPressEscape() {
        cancel()
    }

    public func hotkeyDidPressConfirm() {
        commitSelection()
    }

    public func hotkeyDidPressArrow(down: Bool) {
        guard isSwitcherVisible else { return }
        if down {
            cycle.advance()
        } else {
            cycle.retreat()
        }
        panel.updateSelection(selectedIndex: cycle.selectedIndex)
    }

    public func hotkeyDidPressQuickSelect(index: Int) {
        guard isSwitcherVisible, cycle.windows.indices.contains(index) else { return }
        cycle.select(index: index)
        commitSelection()
    }

    public func commitSelection() {
        guard isSwitcherVisible else { return }
        let selected = cycle.selected
        dismiss()
        if let selected {
            activator.activate(selected)
        }
    }

    public func cancel() {
        dismiss()
    }

    private func dismiss() {
        isSwitcherVisible = false
        activeModifier = nil
        panel.orderOut(nil)
    }

    private static func headerTitle(
        modifier: SwitcherModifier,
        scope: SwitcherScope,
        activeAppName: String?
    ) -> String {
        let shortcut = modifier == .command ? "⌘ Tab" : "⌥ Tab"
        switch scope {
        case .appMainWindows:
            return "\(shortcut)  ·  Apps"
        case .activeAppWindows:
            if let name = activeAppName, !name.isEmpty {
                return "\(shortcut)  ·  \(name)"
            }
            return "\(shortcut)  ·  Active App"
        case .allWindows:
            return "\(shortcut)  ·  All Windows"
        }
    }
}
