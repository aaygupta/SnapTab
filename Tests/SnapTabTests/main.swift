import Foundation
import SnapTabCore

let windows = [
    WindowRecord(id: 1, appName: "Browser", title: "Inbox", pid: 100),
    WindowRecord(id: 2, appName: "Editor", title: "Notes.swift", pid: 200),
    WindowRecord(id: 3, appName: "Browser", title: "Docs", pid: 100),
]

var cycle = WindowCycle(windows: windows)
precondition(cycle.selected?.id == 1, "cycle starts on first window")
cycle.advance()
precondition(cycle.selected?.id == 2, "advance selects next window")
cycle.advance()
precondition(cycle.selected?.id == 3, "advance selects third window")
cycle.advance()
precondition(cycle.selected?.id == 1, "advance wraps to first window")
cycle.retreat()
precondition(cycle.selected?.id == 3, "retreat wraps to last window")
cycle.select(index: 1)
precondition(cycle.selected?.id == 2, "select sets index directly")

let empty = WindowCycle(windows: [])
precondition(empty.selected == nil, "empty cycle has no selection")

let untitled = WindowRecord(id: 4, appName: "Terminal", title: "")
precondition(untitled.displayTitle == "Terminal", "empty title falls back to app name")
precondition(windows[0].displayTitle == "Browser — Inbox", "displayTitle formats app and title")

// Test WindowFilter scopes
let mainPerApp = WindowFilter.filter(windows, scope: .appMainWindows, activePID: 100)
precondition(mainPerApp.map(\.id) == [1, 2], "appMainWindows keeps one main window per app in MRU order")

let activeMultiWindow = WindowFilter.filter(windows, scope: .activeAppWindows, activePID: 100)
precondition(activeMultiWindow.map(\.id) == [1, 3], "activeAppWindows filters to active app when it has multiple windows")

let activeSingleWindow = WindowFilter.filter(windows, scope: .activeAppWindows, activePID: 200)
precondition(activeSingleWindow.map(\.id) == [2], "activeAppWindows strictly returns only active app windows")

let allWindows = WindowFilter.filter(windows, scope: .allWindows, activePID: 100)
precondition(allWindows.map(\.id) == [1, 2, 3], "allWindows returns all windows")

// Test dynamic MRU sorting: current app is #1, last switched app is #2
let mruWindows = [
    WindowRecord(id: 1, appName: "Browser", title: "Inbox", pid: 100),
    WindowRecord(id: 2, appName: "Editor", title: "Notes.swift", pid: 200),
    WindowRecord(id: 3, appName: "Terminal", title: "zsh", pid: 300),
]
let sortedMRU = WindowFilter.sortByMRU(mruWindows, recentPIDs: [300, 100])
precondition(sortedMRU.map(\.pid) == [300, 100, 200], "sortByMRU places current app #1 and last switched app #2")

// Test SwitcherPreferences defaults & mutability
let suiteName = "SnapTabTests.\(UUID().uuidString)"
let defaults = UserDefaults(suiteName: suiteName)!
let prefs = SwitcherPreferences(defaults: defaults)
precondition(prefs.isCmdTabEnabled && prefs.isAltTabEnabled, "both shortcuts enabled by default")
precondition(prefs.cmdTabScope == .appMainWindows, "cmd+tab defaults to one window per app")
precondition(prefs.altTabScope == .activeAppWindows, "alt+tab defaults to active app windows")
prefs.cmdTabScope = .allWindows
prefs.altTabScope = .appMainWindows
precondition(prefs.scope(for: .command) == .allWindows, "cmd+tab scope is configurable")
precondition(prefs.scope(for: .option) == .appMainWindows, "alt+tab scope is configurable")
prefs.isCmdTabEnabled = false
precondition(!prefs.isEnabled(for: .command), "disabling cmd+tab updates preference")
precondition(prefs.isEnabled(for: .option), "alt+tab remains enabled")
precondition(prefs.showMenuBarIcon, "menu bar icon is shown by default")
prefs.showMenuBarIcon = false
precondition(!prefs.showMenuBarIcon, "hiding menu bar icon updates preference")
prefs.showMenuBarIcon = true
precondition(prefs.showMenuBarIcon, "showing menu bar icon updates preference")
precondition(!prefs.isMouseSupportEnabled, "mouse support is disabled by default")
prefs.isMouseSupportEnabled = true
precondition(prefs.isMouseSupportEnabled, "enabling mouse support updates preference")
prefs.isMouseSupportEnabled = false
precondition(!prefs.isMouseSupportEnabled, "disabling mouse support updates preference")
defaults.removePersistentDomain(forName: suiteName)

print("PASS: all SnapTabCore tests passed")
