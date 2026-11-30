import SwiftTerm
import XCTest
@testable import Shade

final class TerminalDelegateProxyTests: XCTestCase {
    @MainActor
    func testLinkDelegatePreservesTheRelativePath() {
        let proxy = TerminalDelegateProxy(forward: nil)
        var link: String?
        proxy.onOpenLink = { link = $0.link }

        proxy.requestOpenLink(
            source: ActivityTerminalView(frame: .zero),
            request: TerminalLinkRequest(link: "Sources/main.swift", params: [:], isExplicit: false)
        )

        XCTAssertEqual(link, "Sources/main.swift")
    }

    @MainActor
    func testExplicitShadeInputNotifiesRespawnPolicy() {
        let view = ActivityTerminalView(frame: .zero)
        var inputCount = 0
        view.onUserInput = { inputCount += 1 }

        view.sendUserInput([0x03])

        XCTAssertEqual(inputCount, 1)
    }

    @MainActor
    func testHandledVisualBellSuppressesForwardedAudibleBell() {
        let forward = BellRecordingDelegate()
        let proxy = TerminalDelegateProxy(forward: forward)
        proxy.onBell = { true }

        proxy.bell(source: ActivityTerminalView(frame: .zero), style: .sound)

        XCTAssertEqual(forward.bellCount, 0)
    }

    @MainActor
    func testUnhandledBellUsesForwardDelegate() {
        let forward = BellRecordingDelegate()
        let proxy = TerminalDelegateProxy(forward: forward)
        proxy.onBell = { false }

        proxy.bell(source: ActivityTerminalView(frame: .zero), style: .sound)

        XCTAssertEqual(forward.bellCount, 1)
    }
}

private final class BellRecordingDelegate: TerminalViewDelegate {
    var bellCount = 0

    func sizeChanged(source: TerminalView, newCols: Int, newRows: Int) {}
    func setTerminalTitle(source: TerminalView, title: String) {}
    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
    func send(source: TerminalView, data: ArraySlice<UInt8>) {}
    func scrolled(source: TerminalView, position: Double) {}

    func bell(source: TerminalView) {
        bellCount += 1
    }

    func rangeChanged(source: TerminalView, startY: Int, endY: Int) {}
}
