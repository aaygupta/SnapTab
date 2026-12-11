import AppKit
import Foundation
import ServiceManagement

@MainActor
final class SettingsWindowController: NSWindowController {
    private let preferences: SwitcherPreferences
    private let onPreferencesChanged: () -> Void
    private let onToggleLaunchAtLogin: () -> Void
    private let onOpenAccessibilitySettings: () -> Void
    private let onQuit: () -> Void

    private let statusDot = NSView()
    private let statusLabel = NSTextField(labelWithString: "")
    private let statusPill = NSView()
    private let permissionButton = NSButton(title: "Grant Permission...", target: nil, action: nil)

    private let cmdTabSwitch = NSSwitch()
    private let cmdTabScopePopup = NSPopUpButton(frame: .zero, pullsDown: false)

    private let altTabSwitch = NSSwitch()
    private let altTabScopePopup = NSPopUpButton(frame: .zero, pullsDown: false)

    private let showMenuBarIconSwitch = NSSwitch()
    private let mouseSupportSwitch = NSSwitch()
    private let launchAtLoginSwitch = NSSwitch()

    init(
        preferences: SwitcherPreferences,
        onPreferencesChanged: @escaping () -> Void,
        onToggleLaunchAtLogin: @escaping () -> Void,
        onOpenAccessibilitySettings: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.preferences = preferences
        self.onPreferencesChanged = onPreferencesChanged
        self.onToggleLaunchAtLogin = onToggleLaunchAtLogin
        self.onOpenAccessibilitySettings = onOpenAccessibilitySettings
        self.onQuit = onQuit

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 380),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "\(AppDelegate.appName) Settings"
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.backgroundColor = .windowBackgroundColor
        window.center()

        super.init(window: window)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        guard let contentView = window?.contentView else { return }

        let rootStack = NSStackView()
        rootStack.orientation = .vertical
        rootStack.alignment = .leading
        rootStack.spacing = 16
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(rootStack)

        NSLayoutConstraint.activate([
            rootStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            rootStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            rootStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            rootStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -18),
        ])

        // Header
        let headerRow = makeHeaderRow()
        rootStack.addArrangedSubview(headerRow)
        headerRow.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        // Shortcuts section
        rootStack.addArrangedSubview(makeSectionHeader("SHORTCUTS"))

        cmdTabSwitch.controlSize = .small
        cmdTabSwitch.target = self
        cmdTabSwitch.action = #selector(cmdTabToggled)
        configureScopePopup(cmdTabScopePopup, action: #selector(cmdTabScopeChanged))

        altTabSwitch.controlSize = .small
        altTabSwitch.target = self
        altTabSwitch.action = #selector(altTabToggled)
        configureScopePopup(altTabScopePopup, action: #selector(altTabScopeChanged))

        let shortcutsCard = makeCard(rows: [
            makeShortcutRow(
                keycap: "⌘ Tab",
                title: "Command + Tab",
                toggle: cmdTabSwitch,
                popup: cmdTabScopePopup
            ),
            makeShortcutRow(
                keycap: "⌥ Tab",
                title: "Option + Tab",
                toggle: altTabSwitch,
                popup: altTabScopePopup
            ),
        ])
        rootStack.addArrangedSubview(shortcutsCard)
        shortcutsCard.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        // General section
        rootStack.addArrangedSubview(makeSectionHeader("GENERAL"))

        showMenuBarIconSwitch.controlSize = .small
        showMenuBarIconSwitch.target = self
        showMenuBarIconSwitch.action = #selector(showMenuBarIconToggled)

        mouseSupportSwitch.controlSize = .small
        mouseSupportSwitch.target = self
        mouseSupportSwitch.action = #selector(mouseSupportToggled)

        var generalRows: [NSView] = [
            makeToggleRow(
                title: "Show icon in menu bar",
                subtitle: "When hidden, open \(AppDelegate.appName) from Applications or Spotlight to access Settings.",
                toggle: showMenuBarIconSwitch
            ),
            makeToggleRow(
                title: "Enable mouse support",
                subtitle: "Allow hovering and clicking items in the switcher popup.",
                toggle: mouseSupportSwitch
            ),
        ]

        if Bundle.main.bundlePath.hasSuffix(".app") {
            launchAtLoginSwitch.controlSize = .small
            launchAtLoginSwitch.target = self
            launchAtLoginSwitch.action = #selector(launchAtLoginToggled)
            generalRows.append(
                makeToggleRow(
                    title: "Launch at Login",
                    subtitle: "Automatically start \(AppDelegate.appName) when you log in.",
                    toggle: launchAtLoginSwitch
                )
            )
        }

        let generalCard = makeCard(rows: generalRows)
        rootStack.addArrangedSubview(generalCard)
        generalCard.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        // Footer
        let footerNote = NSTextField(labelWithString: "\(AppDelegate.appName) v\(AppDelegate.appVersion)")
        footerNote.font = .systemFont(ofSize: 11)
        footerNote.textColor = .tertiaryLabelColor

        let quitButton = NSButton(title: "Quit \(AppDelegate.appName)", target: self, action: #selector(quitClicked))
        quitButton.bezelStyle = .rounded

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let footerRow = NSStackView(views: [footerNote, spacer, quitButton])
        footerRow.orientation = .horizontal
        footerRow.alignment = .centerY
        footerRow.translatesAutoresizingMaskIntoConstraints = false
        rootStack.addArrangedSubview(footerRow)
        footerRow.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        window?.layoutIfNeeded()
        if let fittingHeight = window?.contentView?.fittingSize.height {
            window?.setContentSize(NSSize(width: 460, height: fittingHeight))
        }
    }

    private func makeHeaderRow() -> NSView {
        // App icon
        let iconView = NSImageView()
        iconView.image = NSApp.applicationIconImage
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 44),
            iconView.heightAnchor.constraint(equalToConstant: 44),
        ])

        let titleLabel = NSTextField(labelWithString: AppDelegate.appName)
        titleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLabel.textColor = .labelColor

        let subtitleLabel = NSTextField(labelWithString: "Minimal window switcher")
        subtitleLabel.font = .systemFont(ofSize: 12)
        subtitleLabel.textColor = .secondaryLabelColor

        let titleStack = NSStackView(views: [titleLabel, subtitleLabel])
        titleStack.orientation = .vertical
        titleStack.alignment = .leading
        titleStack.spacing = 1

        // Status pill
        statusPill.wantsLayer = true
        statusPill.layer?.cornerRadius = 10
        statusPill.translatesAutoresizingMaskIntoConstraints = false

        statusDot.wantsLayer = true
        statusDot.layer?.cornerRadius = 4
        statusDot.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            statusDot.widthAnchor.constraint(equalToConstant: 8),
            statusDot.heightAnchor.constraint(equalToConstant: 8),
        ])

        statusLabel.font = .systemFont(ofSize: 11, weight: .medium)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        let pillStack = NSStackView(views: [statusDot, statusLabel])
        pillStack.orientation = .horizontal
        pillStack.alignment = .centerY
        pillStack.spacing = 6
        pillStack.translatesAutoresizingMaskIntoConstraints = false
        statusPill.addSubview(pillStack)
        NSLayoutConstraint.activate([
            pillStack.topAnchor.constraint(equalTo: statusPill.topAnchor, constant: 4),
            pillStack.bottomAnchor.constraint(equalTo: statusPill.bottomAnchor, constant: -4),
            pillStack.leadingAnchor.constraint(equalTo: statusPill.leadingAnchor, constant: 9),
            pillStack.trailingAnchor.constraint(equalTo: statusPill.trailingAnchor, constant: -9),
        ])

        permissionButton.bezelStyle = .rounded
        permissionButton.controlSize = .small
        permissionButton.target = self
        permissionButton.action = #selector(openAccessibilityClicked)

        let rightStack = NSStackView(views: [statusPill, permissionButton])
        rightStack.orientation = .vertical
        rightStack.alignment = .trailing
        rightStack.spacing = 6

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let row = NSStackView(views: [iconView, titleStack, spacer, rightStack])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        return row
    }

    private func makeSectionHeader(_ title: String) -> NSTextField {
        let label = NSTextField(labelWithString: title)
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.textColor = .secondaryLabelColor
        return label
    }

    private func makeCard(rows: [NSView]) -> NSView {
        let card = CardContainerView()
        card.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ])

        for (index, row) in rows.enumerated() {
            if index > 0 {
                let divider = NSBox()
                divider.boxType = .separator
                divider.translatesAutoresizingMaskIntoConstraints = false
                stack.addArrangedSubview(divider)
                NSLayoutConstraint.activate([
                    divider.leadingAnchor.constraint(equalTo: stack.leadingAnchor, constant: 14),
                    divider.trailingAnchor.constraint(equalTo: stack.trailingAnchor, constant: -14),
                ])
            }
            stack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }

        return card
    }

    private func makeShortcutRow(
        keycap: String,
        title: String,
        toggle: NSSwitch,
        popup: NSPopUpButton
    ) -> NSView {
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false

        let keycapView = makeKeycapBadge(keycap)

        let titleLabel = NSTextField(labelWithString: title)
        titleLabel.font = .systemFont(ofSize: 13, weight: .medium)
        titleLabel.textColor = .labelColor

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let row = NSStackView(views: [keycapView, titleLabel, spacer, popup, toggle])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(row)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: container.topAnchor, constant: 11),
            row.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -11),
            row.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -14),
        ])

        return container
    }

    private func makeToggleRow(title: String, subtitle: String, toggle: NSSwitch) -> NSView {
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = NSTextField(labelWithString: title)
        titleLabel.font = .systemFont(ofSize: 13, weight: .medium)
        titleLabel.textColor = .labelColor

        let subtitleLabel = NSTextField(wrappingLabelWithString: subtitle)
        subtitleLabel.font = .systemFont(ofSize: 11)
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.preferredMaxLayoutWidth = 310

        let textStack = NSStackView(views: [titleLabel, subtitleLabel])
        textStack.orientation = .vertical
        textStack.alignment = .leading
        textStack.spacing = 2

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let row = NSStackView(views: [textStack, spacer, toggle])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(row)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: container.topAnchor, constant: 11),
            row.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -11),
            row.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -14),
        ])

        return container
    }

    private func makeKeycapBadge(_ text: String) -> NSView {
        let badge = NSView()
        badge.wantsLayer = true
        badge.layer?.cornerRadius = 6
        badge.layer?.backgroundColor = NSColor.quaternaryLabelColor.withAlphaComponent(0.35).cgColor
        badge.translatesAutoresizingMaskIntoConstraints = false

        let label = NSTextField(labelWithString: text)
        label.font = .monospacedSystemFont(ofSize: 11, weight: .semibold)
        label.textColor = .labelColor
        label.alignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        badge.addSubview(label)

        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: badge.topAnchor, constant: 3),
            label.bottomAnchor.constraint(equalTo: badge.bottomAnchor, constant: -3),
            label.leadingAnchor.constraint(equalTo: badge.leadingAnchor, constant: 7),
            label.trailingAnchor.constraint(equalTo: badge.trailingAnchor, constant: -7),
            badge.widthAnchor.constraint(greaterThanOrEqualToConstant: 52),
        ])

        return badge
    }

    private func configureScopePopup(_ popup: NSPopUpButton, action: Selector) {
        popup.removeAllItems()
        popup.controlSize = .small
        popup.font = .systemFont(ofSize: 12)
        for scope in SwitcherScope.allCases {
            popup.addItem(withTitle: scope.displayName)
            popup.lastItem?.representedObject = scope.rawValue
        }
        popup.target = self
        popup.action = action
        popup.setContentHuggingPriority(.required, for: .horizontal)
    }

    func showSettings(isActive: Bool) {
        refresh(isActive: isActive)
        if window?.isVisible != true {
            window?.center()
        }
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    func refresh(isActive: Bool) {
        if isActive {
            statusLabel.stringValue = "Active"
            statusLabel.textColor = .systemGreen
            statusDot.layer?.backgroundColor = NSColor.systemGreen.cgColor
            statusPill.layer?.backgroundColor = NSColor.systemGreen.withAlphaComponent(0.14).cgColor
            permissionButton.isHidden = true
        } else {
            statusLabel.stringValue = "Permission Needed"
            statusLabel.textColor = .systemOrange
            statusDot.layer?.backgroundColor = NSColor.systemOrange.cgColor
            statusPill.layer?.backgroundColor = NSColor.systemOrange.withAlphaComponent(0.14).cgColor
            permissionButton.isHidden = false
        }

        cmdTabSwitch.state = preferences.isCmdTabEnabled ? .on : .off
        cmdTabScopePopup.isEnabled = preferences.isCmdTabEnabled
        selectScope(preferences.cmdTabScope, in: cmdTabScopePopup)

        altTabSwitch.state = preferences.isAltTabEnabled ? .on : .off
        altTabScopePopup.isEnabled = preferences.isAltTabEnabled
        selectScope(preferences.altTabScope, in: altTabScopePopup)

        showMenuBarIconSwitch.state = preferences.showMenuBarIcon ? .on : .off
        mouseSupportSwitch.state = preferences.isMouseSupportEnabled ? .on : .off

        if Bundle.main.bundlePath.hasSuffix(".app") {
            launchAtLoginSwitch.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
        }
    }

    private func selectScope(_ scope: SwitcherScope, in popup: NSPopUpButton) {
        for (index, item) in popup.itemArray.enumerated() {
            if let raw = item.representedObject as? String, raw == scope.rawValue {
                popup.selectItem(at: index)
                return
            }
        }
    }

    @objc private func cmdTabToggled() {
        preferences.isCmdTabEnabled = (cmdTabSwitch.state == .on)
        cmdTabScopePopup.isEnabled = preferences.isCmdTabEnabled
        onPreferencesChanged()
    }

    @objc private func cmdTabScopeChanged() {
        guard let raw = cmdTabScopePopup.selectedItem?.representedObject as? String,
              let scope = SwitcherScope(rawValue: raw)
        else { return }
        preferences.cmdTabScope = scope
        onPreferencesChanged()
    }

    @objc private func altTabToggled() {
        preferences.isAltTabEnabled = (altTabSwitch.state == .on)
        altTabScopePopup.isEnabled = preferences.isAltTabEnabled
        onPreferencesChanged()
    }

    @objc private func altTabScopeChanged() {
        guard let raw = altTabScopePopup.selectedItem?.representedObject as? String,
              let scope = SwitcherScope(rawValue: raw)
        else { return }
        preferences.altTabScope = scope
        onPreferencesChanged()
    }

    @objc private func showMenuBarIconToggled() {
        preferences.showMenuBarIcon = (showMenuBarIconSwitch.state == .on)
        onPreferencesChanged()
    }

    @objc private func mouseSupportToggled() {
        preferences.isMouseSupportEnabled = (mouseSupportSwitch.state == .on)
        onPreferencesChanged()
    }

    @objc private func launchAtLoginToggled() {
        onToggleLaunchAtLogin()
    }

    @objc private func openAccessibilityClicked() {
        onOpenAccessibilitySettings()
    }

    @objc private func quitClicked() {
        onQuit()
    }
}

private final class CardContainerView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.borderWidth = 0.5
        updateColors()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColors()
    }

    private func updateColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = NSColor.controlBackgroundColor.withAlphaComponent(0.65).cgColor
            layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.5).cgColor
        }
    }
}
