import AppKit
import Foundation

@MainActor
public final class SwitcherController: HotkeyMonitorDelegate {
    private let preferences: SwitcherPreferences
    private let enumerator: WindowEnumerator
    private let activator: WindowActivator
    private let panel: SwitcherPanel

    private var cycle = WindowCycle(windows: [])
    private var recentPIDs: [pid_t] = []
    private var workspaceObserver: NSObjectProtocol?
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

        if let frontPID = NSWorkspace.shared.frontmostApplication?.processIdentifier {
            self.recentPIDs = [frontPID]
        }

        self.workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.activationPolicy == .regular
            else { return }
            let pid = app.processIdentifier
            Task { @MainActor [weak self] in
                self?.recordActivation(pid: pid)
            }
        }

        self.panel.onSelectIndex = { [weak self] index in
            guard let self, self.preferences.isMouseSupportEnabled else { return }
            self.cycle.select(index: index)
            self.commitSelection()
        }

        self.panel.onHoverIndex = { [weak self] index in
            guard let self, self.isSwitcherVisible, self.preferences.isMouseSupportEnabled else { return }
            self.cycle.select(index: index)
            self.panel.updateSelection(selectedIndex: self.cycle.selectedIndex)
        }
    }

    private func recordActivation(pid: pid_t) {
        if recentPIDs.first == pid { return }
        recentPIDs.removeAll { $0 == pid }
        recentPIDs.insert(pid, at: 0)
    }

    public func hotkeyDidTriggerTab(modifier: SwitcherModifier, reverse: Bool) {
        if !isSwitcherVisible {
            let allWindows = enumerator.fetchWindows()
            let scope = preferences.scope(for: modifier)
            let activeApp = NSWorkspace.shared.frontmostApplication
            if let activePID = activeApp?.processIdentifier {
                recordActivation(pid: activePID)
            }
            let filtered = WindowFilter.filter(
                allWindows,
                scope: scope,
                activePID: activeApp?.processIdentifier
            )
            let windows = WindowFilter.sortByMRU(filtered, recentPIDs: recentPIDs)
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
            panel.ignoresMouseEvents = !preferences.isMouseSupportEnabled
            panel.update(cycle: cycle, headerTitle: AppDelegate.appName)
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
            recordActivation(pid: selected.pid)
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
}
