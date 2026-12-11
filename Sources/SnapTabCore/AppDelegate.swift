import AppKit
import Foundation
import ServiceManagement

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    public static let appName = "SnapTab"
    public static let appVersion = "1.0.1"

    private let preferences = SwitcherPreferences()
    private lazy var controller = SwitcherController(preferences: preferences)
    private lazy var hotkeyMonitor = HotkeyMonitor(preferences: preferences)

    private var statusItem: NSStatusItem?
    private var statusMenuItem: NSMenuItem?
    private var permissionMenuItem: NSMenuItem?

    private var cmdTabEnabledItem: NSMenuItem?
    private var cmdTabScopeItems: [SwitcherScope: NSMenuItem] = [:]

    private var altTabEnabledItem: NSMenuItem?
    private var altTabScopeItems: [SwitcherScope: NSMenuItem] = [:]

    private var launchAtLoginItem: NSMenuItem?
    private var permissionTimer: Timer?
    private var isAccessibilityActive = false
    private var settingsWindowController: SettingsWindowController?

    public override init() {
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setupStatusBar()

        hotkeyMonitor.delegate = controller
        startMonitoringIfTrusted(prompt: true)
    }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return true
    }

    public func applicationWillTerminate(_ notification: Notification) {
        permissionTimer?.invalidate()
        permissionTimer = nil
        hotkeyMonitor.stop()
    }

    private func setupStatusBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = makeMenuBarIcon()
        item.button?.toolTip = Self.appName

        let menu = NSMenu()

        let status = NSMenuItem(title: "\(Self.appName): Starting...", action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        statusMenuItem = status

        let permission = NSMenuItem(
            title: "Grant Accessibility Permission...",
            action: #selector(openAccessibilitySettings),
            keyEquivalent: ""
        )
        permission.target = self
        permission.isHidden = true
        menu.addItem(permission)
        permissionMenuItem = permission

        menu.addItem(.separator())

        // Cmd + Tab submenu
        let cmdTabRoot = NSMenuItem(title: "⌘ Cmd + Tab", action: nil, keyEquivalent: "")
        let cmdTabMenu = NSMenu()
        let cmdEnabled = NSMenuItem(title: "Enabled", action: #selector(toggleCmdTab), keyEquivalent: "")
        cmdEnabled.target = self
        cmdTabMenu.addItem(cmdEnabled)
        cmdTabEnabledItem = cmdEnabled
        cmdTabMenu.addItem(.separator())

        for scope in SwitcherScope.allCases {
            let scopeItem = NSMenuItem(
                title: scope.displayName,
                action: #selector(selectCmdTabScope(_:)),
                keyEquivalent: ""
            )
            scopeItem.target = self
            scopeItem.representedObject = scope.rawValue
            cmdTabMenu.addItem(scopeItem)
            cmdTabScopeItems[scope] = scopeItem
        }
        cmdTabRoot.submenu = cmdTabMenu
        menu.addItem(cmdTabRoot)

        // Option (Alt) + Tab submenu
        let altTabRoot = NSMenuItem(title: "⌥ Option (Alt) + Tab", action: nil, keyEquivalent: "")
        let altTabMenu = NSMenu()
        let altEnabled = NSMenuItem(title: "Enabled", action: #selector(toggleAltTab), keyEquivalent: "")
        altEnabled.target = self
        altTabMenu.addItem(altEnabled)
        altTabEnabledItem = altEnabled
        altTabMenu.addItem(.separator())

        for scope in SwitcherScope.allCases {
            let scopeItem = NSMenuItem(
                title: scope.displayName,
                action: #selector(selectAltTabScope(_:)),
                keyEquivalent: ""
            )
            scopeItem.target = self
            scopeItem.representedObject = scope.rawValue
            altTabMenu.addItem(scopeItem)
            altTabScopeItems[scope] = scopeItem
        }
        altTabRoot.submenu = altTabMenu
        menu.addItem(altTabRoot)

        menu.addItem(.separator())

        let settings = NSMenuItem(
            title: "Settings...",
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settings.target = self
        menu.addItem(settings)

        let hideIcon = NSMenuItem(
            title: "Hide Menu Bar Icon",
            action: #selector(hideMenuBarIcon),
            keyEquivalent: ""
        )
        hideIcon.target = self
        menu.addItem(hideIcon)

        if Bundle.main.bundlePath.hasSuffix(".app") {
            let loginItem = NSMenuItem(
                title: "Launch at Login",
                action: #selector(toggleLaunchAtLogin),
                keyEquivalent: ""
            )
            loginItem.target = self
            menu.addItem(loginItem)
            launchAtLoginItem = loginItem
        }

        let about = NSMenuItem(
            title: "About \(Self.appName)",
            action: #selector(showAbout),
            keyEquivalent: ""
        )
        about.target = self
        menu.addItem(about)

        let quit = NSMenuItem(
            title: "Quit \(Self.appName)",
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quit.target = self
        menu.addItem(quit)

        item.menu = menu
        item.isVisible = preferences.showMenuBarIcon
        statusItem = item

        refreshMenuStates()
    }

    private func refreshMenuStates() {
        statusItem?.isVisible = preferences.showMenuBarIcon

        cmdTabEnabledItem?.state = preferences.isCmdTabEnabled ? .on : .off
        for (scope, item) in cmdTabScopeItems {
            item.state = (preferences.cmdTabScope == scope) ? .on : .off
        }

        altTabEnabledItem?.state = preferences.isAltTabEnabled ? .on : .off
        for (scope, item) in altTabScopeItems {
            item.state = (preferences.altTabScope == scope) ? .on : .off
        }

        if let loginItem = launchAtLoginItem {
            loginItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
        }

        settingsWindowController?.refresh(isActive: isAccessibilityActive)
    }

    private func startMonitoringIfTrusted(prompt: Bool) {
        let trusted = HotkeyMonitor.isAccessibilityTrusted(prompt: prompt)
        if trusted && hotkeyMonitor.start() {
            permissionTimer?.invalidate()
            permissionTimer = nil
            isAccessibilityActive = true
            statusMenuItem?.title = "\(Self.appName): Active"
            permissionMenuItem?.isHidden = true
        } else {
            isAccessibilityActive = false
            statusMenuItem?.title = "Accessibility Permission Required"
            permissionMenuItem?.isHidden = false
            schedulePermissionCheck()
        }
        settingsWindowController?.refresh(isActive: isAccessibilityActive)
    }

    private func schedulePermissionCheck() {
        guard permissionTimer == nil else { return }
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.startMonitoringIfTrusted(prompt: false)
            }
        }
    }

    @objc private func toggleCmdTab() {
        preferences.isCmdTabEnabled.toggle()
        refreshMenuStates()
    }

    @objc private func toggleAltTab() {
        preferences.isAltTabEnabled.toggle()
        refreshMenuStates()
    }

    @objc private func selectCmdTabScope(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let scope = SwitcherScope(rawValue: raw)
        else { return }
        preferences.cmdTabScope = scope
        refreshMenuStates()
    }

    @objc private func selectAltTabScope(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let scope = SwitcherScope(rawValue: raw)
        else { return }
        preferences.altTabScope = scope
        refreshMenuStates()
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Could Not Update Launch at Login"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
        refreshMenuStates()
    }

    @objc private func showAbout() {
        let alert = NSAlert()
        alert.messageText = "\(Self.appName) \(Self.appVersion)"
        alert.informativeText = """
        Minimal, text-only macOS window switcher.
        Started by Ankit Gupta.
        Open source under the MIT License.
        """
        alert.alertStyle = .informational
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    @objc private func openAccessibilitySettings() {
        _ = HotkeyMonitor.isAccessibilityTrusted(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        schedulePermissionCheck()
    }

    @objc private func openSettings() {
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(
                preferences: preferences,
                onPreferencesChanged: { [weak self] in
                    self?.refreshMenuStates()
                },
                onToggleLaunchAtLogin: { [weak self] in
                    self?.toggleLaunchAtLogin()
                },
                onOpenAccessibilitySettings: { [weak self] in
                    self?.openAccessibilitySettings()
                },
                onQuit: { [weak self] in
                    self?.quitApp()
                }
            )
        }
        settingsWindowController?.showSettings(isActive: isAccessibilityActive)
    }

    @objc private func hideMenuBarIcon() {
        preferences.showMenuBarIcon = false
        refreshMenuStates()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    private func makeMenuBarIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            let strokeColor = NSColor.black
            strokeColor.setStroke()
            strokeColor.setFill()

            // Back window (top-left)
            let backRect = NSRect(x: 1.5, y: 6.0, width: 11.5, height: 9.5)
            let backPath = NSBezierPath(roundedRect: backRect, xRadius: 2.2, yRadius: 2.2)
            backPath.lineWidth = 1.3
            backPath.stroke()

            let backDivider = NSBezierPath()
            backDivider.move(to: NSPoint(x: backRect.minX, y: backRect.maxY - 2.8))
            backDivider.line(to: NSPoint(x: backRect.maxX, y: backRect.maxY - 2.8))
            backDivider.lineWidth = 1.0
            backDivider.stroke()

            // Front window (bottom-right) — clear area behind it so back lines don't show through
            let frontRect = NSRect(x: 5.0, y: 2.5, width: 11.5, height: 9.5)
            let frontClearPath = NSBezierPath(roundedRect: frontRect, xRadius: 2.2, yRadius: 2.2)
            NSGraphicsContext.current?.compositingOperation = .clear
            frontClearPath.fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver

            let frontPath = NSBezierPath(roundedRect: frontRect, xRadius: 2.2, yRadius: 2.2)
            frontPath.lineWidth = 1.3
            frontPath.stroke()

            let frontDivider = NSBezierPath()
            frontDivider.move(to: NSPoint(x: frontRect.minX, y: frontRect.maxY - 2.8))
            frontDivider.line(to: NSPoint(x: frontRect.maxX, y: frontRect.maxY - 2.8))
            frontDivider.lineWidth = 1.0
            frontDivider.stroke()

            // Subtle traffic-light dots in front window titlebar
            let dotRadius: CGFloat = 0.65
            let dotY = frontRect.maxY - 1.4
            for offsetX in [2.1, 3.8, 5.5] as [CGFloat] {
                let dotRect = NSRect(
                    x: frontRect.minX + offsetX - dotRadius,
                    y: dotY - dotRadius,
                    width: dotRadius * 2,
                    height: dotRadius * 2
                )
                NSBezierPath(ovalIn: dotRect).fill()
            }

            return true
        }
        image.isTemplate = true
        return image
    }
}
