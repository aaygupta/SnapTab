import Foundation

public struct WindowRecord: Equatable, Hashable, Sendable, Identifiable {
    public let id: UInt32
    public let pid: pid_t
    public let appName: String
    public let title: String
    public let isMinimized: Bool

    public init(
        id: UInt32,
        appName: String,
        title: String,
        pid: pid_t = 0,
        isMinimized: Bool = false
    ) {
        self.id = id
        self.pid = pid
        self.appName = appName
        self.title = title
        self.isMinimized = isMinimized
    }

    public var displayTitle: String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedTitle.isEmpty || trimmedTitle == appName {
            return appName
        }
        return "\(appName) — \(trimmedTitle)"
    }
}
