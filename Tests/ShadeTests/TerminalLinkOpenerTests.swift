import XCTest
@testable import Shade

final class TerminalLinkOpenerTests: XCTestCase {
    func testFileUrlIsAlwaysRevealed() {
        let url = URL(fileURLWithPath: "/tmp/report.txt")

        XCTAssertEqual(
            TerminalLinkOpener.resolve(url.absoluteString),
            .reveal(url)
        )
    }

    func testExistingAbsolutePathIsRevealed() {
        XCTAssertEqual(
            TerminalLinkOpener.localFile("/tmp/report.txt", in: "/repo", fileExists: { $0 == "/tmp/report.txt" }),
            URL(fileURLWithPath: "/tmp/report.txt")
        )
    }

    func testRelativePathUsesShellCwd() {
        XCTAssertEqual(
            TerminalLinkOpener.localFile("Sources/main.swift", in: "/repo", fileExists: {
                $0 == "/repo/Sources/main.swift"
            }),
            URL(fileURLWithPath: "/repo/Sources/main.swift")
        )
    }

    func testWebUrlUsesDefaultHandler() {
        let url = URL(string: "https://example.com/docs")!

        XCTAssertEqual(
            TerminalLinkOpener.resolve(url.absoluteString),
            .open(url)
        )
    }

    func testMissingSchemelessPathIsIgnored() {
        XCTAssertNil(TerminalLinkOpener.localFile("not-a-link", in: "/repo", fileExists: { _ in false }))
        XCTAssertNil(TerminalLinkOpener.resolve("not-a-link"))
        XCTAssertNil(TerminalLinkOpener.resolve("/tmp/report.txt"))
    }

    func testLocationSuffixAndLiteralFilenames() {
        for link in ["main.swift:12", "main.swift:12:4"] {
            XCTAssertEqual(TerminalLinkOpener.localFile(link, in: "/repo") { $0 == "/repo/main.swift" }?.path,
                           "/repo/main.swift")
            XCTAssertEqual(TerminalLinkOpener.localFile(link, in: "/repo") { _ in true }?.path,
                           "/repo/" + link)
        }
    }

    func testTildeExpandsOnlyWithTrustedContext() {
        let home = NSHomeDirectory()
        XCTAssertEqual(TerminalLinkOpener.localFile("~/notes.txt", in: "/repo") {
            $0 == home + "/notes.txt"
        }?.path, home + "/notes.txt")
        for directory in ["", "relative", "/bad\0path"] {
            XCTAssertNil(TerminalLinkOpener.localFile("~/notes.txt", in: directory) { _ in true })
        }
    }

    func testUnsafeDirectoryIsRejectedBeforeCheckingAnyFile() {
        for directory in ["/tmp/new\nline", "/tmp/code\u{200B}base", "/tmp/dir\u{202E}name"] {
            for link in ["note.txt", "/tmp/note.txt", "~/note.txt"] {
                XCTAssertNil(TerminalLinkOpener.localFile(link, in: directory) { _ in
                    XCTFail("Untrusted directory must not reach the filesystem")
                    return false
                })
            }
        }
    }
}
