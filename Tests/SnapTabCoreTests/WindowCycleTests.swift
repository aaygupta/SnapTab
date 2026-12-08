import XCTest
@testable import SnapTabCore

final class WindowCycleTests: XCTestCase {
    private let windows = [
        WindowRecord(id: 1, appName: "Browser", title: "Inbox"),
        WindowRecord(id: 2, appName: "Editor", title: "Notes.swift"),
        WindowRecord(id: 3, appName: "Browser", title: "Docs"),
    ]

    func testNextCyclesThroughWindowsAndWraps() {
        var cycle = WindowCycle(windows: windows)

        XCTAssertEqual(cycle.selected?.id, 1)
        cycle.advance()
        XCTAssertEqual(cycle.selected?.id, 2)
        cycle.advance()
        XCTAssertEqual(cycle.selected?.id, 3)
        cycle.advance()
        XCTAssertEqual(cycle.selected?.id, 1)
    }

    func testPreviousFromFirstWindowWrapsToLast() {
        var cycle = WindowCycle(windows: windows)

        cycle.retreat()

        XCTAssertEqual(cycle.selected?.id, 3)
    }

    func testEmptyWindowListHasNoSelectionAndCanAdvance() {
        var cycle = WindowCycle(windows: [])

        cycle.advance()

        XCTAssertNil(cycle.selected)
    }
}
