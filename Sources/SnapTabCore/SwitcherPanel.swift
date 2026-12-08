import AppKit
import Foundation

@MainActor
public final class SwitcherPanel: NSPanel {
    public var onSelectIndex: ((Int) -> Void)?
    public var onHoverIndex: ((Int) -> Void)?

    private let visualEffectView = NSVisualEffectView()
    private let headerTitleLabel = NSTextField(labelWithString: "")
    private let headerCountLabel = NSTextField(labelWithString: "")
    private let topDivider = NSBox()
    private let scrollView = NSScrollView()
    private let stackView = NSStackView()
    private let bottomDivider = NSBox()
    private let footerLabel = NSTextField(labelWithString: "Tab / ⇧Tab cycle  ·  1–9 jump  ·  Esc cancel")

    private var rowViews: [SwitcherRowView] = []

    private let panelWidth: CGFloat = 580
    private let rowHeight: CGFloat = 38
    private let rowSpacing: CGFloat = 3
    private let maxVisibleRows: Int = 11
    private let headerHeight: CGFloat = 36
    private let footerHeight: CGFloat = 28

    public init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 580, height: 140),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )

        level = .floating
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isMovable = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]

        setupViews()
    }

    public override var canBecomeKey: Bool { false }
    public override var canBecomeMain: Bool { false }

    private func setupViews() {
        visualEffectView.material = .hudWindow
        visualEffectView.blendingMode = .behindWindow
        visualEffectView.state = .active
        visualEffectView.wantsLayer = true
        visualEffectView.layer?.cornerRadius = 16
        visualEffectView.layer?.masksToBounds = true
        visualEffectView.layer?.borderWidth = 0.5
        visualEffectView.layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.6).cgColor
        visualEffectView.maskImage = Self.makeRoundedMaskImage(cornerRadius: 16)
        visualEffectView.translatesAutoresizingMaskIntoConstraints = false

        headerTitleLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        headerTitleLabel.textColor = .secondaryLabelColor
        headerTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        headerCountLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        headerCountLabel.textColor = .tertiaryLabelColor
        headerCountLabel.alignment = .right
        headerCountLabel.translatesAutoresizingMaskIntoConstraints = false

        topDivider.boxType = .separator
        topDivider.translatesAutoresizingMaskIntoConstraints = false

        stackView.orientation = .vertical
        stackView.alignment = .leading
        stackView.spacing = rowSpacing
        stackView.translatesAutoresizingMaskIntoConstraints = false

        let documentView = FlippedView()
        documentView.translatesAutoresizingMaskIntoConstraints = false
        documentView.addSubview(stackView)

        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: documentView.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: documentView.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: documentView.trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: documentView.bottomAnchor),
            stackView.widthAnchor.constraint(equalToConstant: panelWidth - 20),
        ])

        scrollView.documentView = documentView
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        bottomDivider.boxType = .separator
        bottomDivider.translatesAutoresizingMaskIntoConstraints = false

        footerLabel.font = .systemFont(ofSize: 11, weight: .regular)
        footerLabel.textColor = .tertiaryLabelColor
        footerLabel.alignment = .center
        footerLabel.translatesAutoresizingMaskIntoConstraints = false

        visualEffectView.addSubview(headerTitleLabel)
        visualEffectView.addSubview(headerCountLabel)
        visualEffectView.addSubview(topDivider)
        visualEffectView.addSubview(scrollView)
        visualEffectView.addSubview(bottomDivider)
        visualEffectView.addSubview(footerLabel)

        NSLayoutConstraint.activate([
            headerTitleLabel.leadingAnchor.constraint(equalTo: visualEffectView.leadingAnchor, constant: 14),
            headerTitleLabel.topAnchor.constraint(equalTo: visualEffectView.topAnchor, constant: 10),

            headerCountLabel.trailingAnchor.constraint(equalTo: visualEffectView.trailingAnchor, constant: -14),
            headerCountLabel.centerYAnchor.constraint(equalTo: headerTitleLabel.centerYAnchor),

            topDivider.topAnchor.constraint(equalTo: visualEffectView.topAnchor, constant: headerHeight),
            topDivider.leadingAnchor.constraint(equalTo: visualEffectView.leadingAnchor, constant: 10),
            topDivider.trailingAnchor.constraint(equalTo: visualEffectView.trailingAnchor, constant: -10),

            scrollView.topAnchor.constraint(equalTo: topDivider.bottomAnchor, constant: 8),
            scrollView.leadingAnchor.constraint(equalTo: visualEffectView.leadingAnchor, constant: 10),
            scrollView.trailingAnchor.constraint(equalTo: visualEffectView.trailingAnchor, constant: -10),
            scrollView.bottomAnchor.constraint(equalTo: bottomDivider.topAnchor, constant: -8),

            bottomDivider.leadingAnchor.constraint(equalTo: visualEffectView.leadingAnchor, constant: 10),
            bottomDivider.trailingAnchor.constraint(equalTo: visualEffectView.trailingAnchor, constant: -10),
            bottomDivider.bottomAnchor.constraint(equalTo: visualEffectView.bottomAnchor, constant: -footerHeight),

            footerLabel.leadingAnchor.constraint(equalTo: visualEffectView.leadingAnchor, constant: 12),
            footerLabel.trailingAnchor.constraint(equalTo: visualEffectView.trailingAnchor, constant: -12),
            footerLabel.centerYAnchor.constraint(equalTo: visualEffectView.bottomAnchor, constant: -(footerHeight / 2)),
        ])

        contentView = visualEffectView
    }

    public func update(cycle: WindowCycle, headerTitle: String) {
        headerTitleLabel.stringValue = headerTitle
        let count = cycle.windows.count
        headerCountLabel.stringValue = count == 1 ? "1 window" : "\(count) windows"

        for view in rowViews {
            stackView.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        rowViews.removeAll(keepingCapacity: true)

        for (index, record) in cycle.windows.enumerated() {
            let row = SwitcherRowView(
                index: index,
                record: record,
                isSelected: index == cycle.selectedIndex,
                width: panelWidth - 20,
                height: rowHeight,
                onClick: { [weak self] in
                    self?.onSelectIndex?(index)
                },
                onHover: { [weak self] in
                    self?.onHoverIndex?(index)
                }
            )
            rowViews.append(row)
            stackView.addArrangedSubview(row)
        }

        let visibleCount = max(1, min(cycle.windows.count, maxVisibleRows))
        let rowsHeight = CGFloat(visibleCount) * rowHeight + CGFloat(max(0, visibleCount - 1)) * rowSpacing
        let totalHeight = headerHeight + 8 + rowsHeight + 8 + footerHeight

        let targetScreen = screenForMouse() ?? NSScreen.main ?? NSScreen.screens.first
        let screenFrame = targetScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)

        let originX = screenFrame.midX - (panelWidth / 2)
        let originY = screenFrame.midY - (totalHeight / 2)
        setFrame(NSRect(x: originX, y: originY, width: panelWidth, height: totalHeight), display: true)
        invalidateShadow()

        scrollToSelected(index: cycle.selectedIndex)
    }

    public func updateSelection(selectedIndex: Int) {
        for (index, row) in rowViews.enumerated() {
            row.setSelected(index == selectedIndex)
        }
        scrollToSelected(index: selectedIndex)
    }

    private func scrollToSelected(index: Int) {
        guard rowViews.indices.contains(index) else { return }
        rowViews[index].scrollToVisible(rowViews[index].bounds)
    }

    private func screenForMouse() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) }
    }

    private static func makeRoundedMaskImage(cornerRadius: CGFloat) -> NSImage {
        let edgeLength = 2.0 * cornerRadius + 1.0
        let size = NSSize(width: edgeLength, height: edgeLength)
        let image = NSImage(size: size, flipped: false) { rect in
            let path = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)
            NSColor.black.setFill()
            path.fill()
            return true
        }
        image.capInsets = NSEdgeInsets(
            top: cornerRadius,
            left: cornerRadius,
            bottom: cornerRadius,
            right: cornerRadius
        )
        image.resizingMode = .stretch
        return image
    }
}

private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

@MainActor
private final class SwitcherRowView: NSView {
    private let onClick: () -> Void
    private let onHover: () -> Void
    private let hasShortcutNumber: Bool
    private let indexBadge = NSView()
    private let indexLabel = NSTextField(labelWithString: "")
    private let appLabel = NSTextField(labelWithString: "")
    private let titleLabel = NSTextField(labelWithString: "")
    private var isSelectedState: Bool
    private var trackingArea: NSTrackingArea?

    init(
        index: Int,
        record: WindowRecord,
        isSelected: Bool,
        width: CGFloat,
        height: CGFloat,
        onClick: @escaping () -> Void,
        onHover: @escaping () -> Void
    ) {
        self.onClick = onClick
        self.onHover = onHover
        self.hasShortcutNumber = index < 9
        self.isSelectedState = isSelected
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: height))

        wantsLayer = true
        layer?.cornerRadius = 9
        translatesAutoresizingMaskIntoConstraints = false

        indexBadge.wantsLayer = true
        indexBadge.layer?.cornerRadius = 5
        indexBadge.translatesAutoresizingMaskIntoConstraints = false

        indexLabel.stringValue = hasShortcutNumber ? "\(index + 1)" : "·"
        indexLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        indexLabel.alignment = .center
        indexLabel.translatesAutoresizingMaskIntoConstraints = false
        indexBadge.addSubview(indexLabel)

        appLabel.stringValue = record.appName
        appLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        appLabel.lineBreakMode = .byTruncatingTail
        appLabel.setContentHuggingPriority(.required, for: .horizontal)
        appLabel.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        appLabel.translatesAutoresizingMaskIntoConstraints = false

        let trimmedTitle = record.title.trimmingCharacters(in: .whitespacesAndNewlines)
        titleLabel.stringValue = (trimmedTitle.isEmpty || trimmedTitle == record.appName) ? "" : "— \(trimmedTitle)"
        titleLabel.font = .systemFont(ofSize: 13, weight: .regular)
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(indexBadge)
        addSubview(appLabel)
        addSubview(titleLabel)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: width),
            heightAnchor.constraint(equalToConstant: height),

            indexBadge.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            indexBadge.centerYAnchor.constraint(equalTo: centerYAnchor),
            indexBadge.widthAnchor.constraint(equalToConstant: 20),
            indexBadge.heightAnchor.constraint(equalToConstant: 20),

            indexLabel.centerXAnchor.constraint(equalTo: indexBadge.centerXAnchor),
            indexLabel.centerYAnchor.constraint(equalTo: indexBadge.centerYAnchor),

            appLabel.leadingAnchor.constraint(equalTo: indexBadge.trailingAnchor, constant: 10),
            appLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            appLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 190),

            titleLabel.leadingAnchor.constraint(equalTo: appLabel.trailingAnchor, constant: 6),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -12),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])

        applyStyle()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyStyle()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        onHover()
    }

    func setSelected(_ selected: Bool) {
        guard isSelectedState != selected else { return }
        isSelectedState = selected
        applyStyle()
    }

    private func applyStyle() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            if isSelectedState {
                layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.92).cgColor
                indexBadge.layer?.backgroundColor = hasShortcutNumber
                    ? NSColor.white.withAlphaComponent(0.2).cgColor
                    : NSColor.clear.cgColor
                indexLabel.textColor = NSColor.white.withAlphaComponent(0.92)
                appLabel.textColor = .white
                titleLabel.textColor = NSColor.white.withAlphaComponent(0.86)
            } else {
                layer?.backgroundColor = NSColor.clear.cgColor
                indexBadge.layer?.backgroundColor = hasShortcutNumber
                    ? NSColor.quaternaryLabelColor.withAlphaComponent(0.35).cgColor
                    : NSColor.clear.cgColor
                indexLabel.textColor = .secondaryLabelColor
                appLabel.textColor = .labelColor
                titleLabel.textColor = .secondaryLabelColor
            }
        }
    }

    override func mouseDown(with event: NSEvent) {
        onClick()
    }
}
