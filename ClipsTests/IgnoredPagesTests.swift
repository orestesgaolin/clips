import AppKit
import CoreData
import XCTest
@testable import Clips

final class IgnoredPagesTests: XCTestCase {
    private var pasteboard: NSPasteboard!
    private var persistence: PersistenceController!

    override func setUp() {
        super.setUp()
        pasteboard = NSPasteboard(name: NSPasteboard.Name("dev.roszkowski.clips.tests.\(UUID().uuidString)"))
        persistence = PersistenceController(inMemory: true)
    }

    override func tearDown() {
        pasteboard.releaseGlobally()
        super.tearDown()
    }

    func testCopyFromIgnoredPageIsNotStoredAndOtherPagesAre() throws {
        let monitor = makeMonitor(ignoredPages: ["passwords.google.com", "chrome://password-manager"])

        copy("hunter2", sourceURL: "https://passwords.google.com/app?pli=1")
        monitor.checkForChanges()
        copy("correct horse", sourceURL: "chrome://password-manager/passwords")
        monitor.checkForChanges()
        XCTAssertEqual(try storedTitles(), [])

        copy("a search result", sourceURL: "https://www.google.com/search?q=passwords.google.com")
        monitor.checkForChanges()
        copy("copied outside of a browser", sourceURL: nil)
        monitor.checkForChanges()
        XCTAssertEqual(try storedTitles(), ["a search result", "copied outside of a browser"])
    }

    func testCopiesMarkedAsConcealedOrTransientAreNotStoredWhileTheSettingIsOn() throws {
        var ignoresMarkedContent = true
        let monitor = ClipboardMonitor(
            persistence: persistence,
            pasteboard: pasteboard,
            frontmostApp: { nil },
            ignoredPages: { [] },
            ignoresMarkedContent: { ignoresMarkedContent }
        )

        copy("hunter2", sourceURL: nil, marker: ClipboardMonitor.concealedType)
        monitor.checkForChanges()
        copy("one-time code", sourceURL: nil, marker: ClipboardMonitor.transientType)
        monitor.checkForChanges()
        XCTAssertEqual(try storedTitles(), [])

        copy("not marked", sourceURL: nil)
        monitor.checkForChanges()
        XCTAssertEqual(try storedTitles(), ["not marked"])

        ignoresMarkedContent = false
        copy("hunter2", sourceURL: nil, marker: ClipboardMonitor.concealedType)
        monitor.checkForChanges()
        copy("one-time code", sourceURL: nil, marker: ClipboardMonitor.transientType)
        monitor.checkForChanges()
        XCTAssertEqual(try storedTitles(), ["not marked", "hunter2", "one-time code"])
    }

    func testRemovingThePatternStoresCopiesFromThatPageAgain() throws {
        var patterns = ["1password.com"]
        let monitor = makeMonitor(ignoredPages: { patterns })

        copy("first secret", sourceURL: "https://my.1password.com/vaults/all")
        monitor.checkForChanges()
        XCTAssertEqual(try storedTitles(), [])

        patterns = []
        copy("second secret", sourceURL: "https://my.1password.com/vaults/all")
        monitor.checkForChanges()
        XCTAssertEqual(try storedTitles(), ["second secret"])
    }

    func testHostPatternCoversSubdomainsButNotLookalikeDomains() {
        assertMatch("1password.com", "https://1password.com/")
        assertMatch("1password.com", "https://my.1password.com/vaults")
        assertMatch("*.1Password.com", "https://MY.1password.com/vaults")
        assertNoMatch("1password.com", "https://not1password.com/")
        assertNoMatch("1password.com", "https://1password.com.evil.test/")
        assertNoMatch("1password.com", "https://evil.test/?next=https://1password.com/")
        assertNoMatch("my.1password.com", "https://1password.com/")
    }

    func testHostPatternWithPathOrPortOnlyCoversThatPartOfTheSite() {
        assertMatch("example.com/vault", "https://example.com/vault")
        assertMatch("example.com/vault", "https://app.example.com/vault/items/1")
        assertNoMatch("example.com/vault", "https://example.com/vaulted")
        assertNoMatch("example.com/vault", "https://example.com/blog")
        assertMatch("localhost:3000", "http://localhost:3000/admin")
        assertNoMatch("localhost:3000", "http://localhost:8080/admin")
    }

    func testPatternWithSchemeIsAPrefixEndingAtAURLBoundary() {
        assertMatch("chrome://password-manager", "chrome://password-manager/passwords")
        assertMatch("about:logins", "about:logins")
        assertMatch("about:logins", "about:logins?filter=example")
        assertMatch("https://example.com", "https://example.com:8443/x")
        assertNoMatch("chrome://password-manager", "chrome://password-manager-internals/")
        assertNoMatch("https://example.com", "https://example.com.evil.test/")
        assertNoMatch("https://example.com", "http://example.com/")
        assertNoMatch("about:logins", "about:blank")
        // A host pattern does not cover a page without a host.
        assertNoMatch("logins", "about:logins")
    }

    // MARK: - Helpers

    private func makeMonitor(ignoredPages: [String]) -> ClipboardMonitor {
        makeMonitor(ignoredPages: { ignoredPages })
    }

    private func makeMonitor(ignoredPages: @escaping () -> [String]) -> ClipboardMonitor {
        ClipboardMonitor(
            persistence: persistence,
            pasteboard: pasteboard,
            frontmostApp: { nil },
            ignoredPages: ignoredPages,
            ignoresMarkedContent: { true }
        )
    }

    private func copy(_ text: String, sourceURL: String?, marker: NSPasteboard.PasteboardType? = nil) {
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        if let marker {
            // Apps write the marker with an empty value.
            item.setData(Data(), forType: marker)
        }
        if let sourceURL {
            item.setString(sourceURL, forType: BrowserPageReader.chromiumSourceURLType)
        }
        pasteboard.clearContents()
        pasteboard.writeObjects([item])
    }

    private func storedTitles() throws -> [String] {
        let request = ClipboardEntry.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: true)]
        return try persistence.context.fetch(request).map(\.title)
    }

    private func assertMatch(_ pattern: String, _ url: String, line: UInt = #line) {
        XCTAssertTrue(IgnoredPageMatcher.matches(url: url, pattern: pattern), "\(pattern) should cover \(url)", line: line)
    }

    private func assertNoMatch(_ pattern: String, _ url: String, line: UInt = #line) {
        XCTAssertFalse(IgnoredPageMatcher.matches(url: url, pattern: pattern), "\(pattern) should not cover \(url)", line: line)
    }
}
