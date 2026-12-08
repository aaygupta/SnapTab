import Foundation

public struct WindowCycle: Sendable, Equatable {
    public let windows: [WindowRecord]
    public private(set) var selectedIndex: Int

    public init(windows: [WindowRecord], selectedIndex: Int = 0) {
        self.windows = windows
        if windows.isEmpty {
            self.selectedIndex = 0
        } else {
            self.selectedIndex = max(0, min(selectedIndex, windows.count - 1))
        }
    }

    public var selected: WindowRecord? {
        guard !windows.isEmpty else { return nil }
        return windows[selectedIndex]
    }

    public mutating func advance() {
        guard !windows.isEmpty else { return }
        selectedIndex = (selectedIndex + 1) % windows.count
    }

    public mutating func retreat() {
        guard !windows.isEmpty else { return }
        selectedIndex = (selectedIndex - 1 + windows.count) % windows.count
    }

    public mutating func select(index: Int) {
        guard windows.indices.contains(index) else { return }
        selectedIndex = index
    }
}
