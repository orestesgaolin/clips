import AppKit
import ApplicationServices

/// Finds the URL of the page a clipboard change came from, so that
/// `ClipboardMonitor` can skip pages listed in Preferences › Ignored Pages.
///
/// There are two sources, and the URLs of both are returned:
/// - Chromium browsers (Chrome, Dia, Arc, Brave, Edge...) attach the page URL
///   to what they copy, as the `org.chromium.source-url` pasteboard type.
/// - The Accessibility API exposes the URL of the web content in the frontmost
///   window. This covers Safari, and Chromium copies without a source URL.
enum BrowserPageReader {
    static let chromiumSourceURLType = NSPasteboard.PasteboardType("org.chromium.source-url")

    /// Browsers whose window is searched for web content when the keyboard
    /// focus is outside of the page, for example in the address bar.
    private static let browserBundleIdPrefixes = [
        "com.apple.Safari",
        "com.google.Chrome",
        "org.chromium.Chromium",
        "company.thebrowser.",
        "com.brave.Browser",
        "com.microsoft.edgemac",
        "com.vivaldi.Vivaldi",
        "com.operasoftware.Opera",
        "org.mozilla.",
        "app.zen-browser.",
        "com.kagi.kagimacOS",
        "com.duckduckgo.macos.browser",
    ]

    private static let messagingTimeout: Float = 0.25
    private static let maxAncestors = 80
    private static let maxSearchedElements = 400

    static func pageURLs(item: NSPasteboardItem, frontmostApp: NSRunningApplication?) -> [String] {
        var urls: [String] = []
        if let sourceURL = item.string(forType: chromiumSourceURLType), !sourceURL.isEmpty {
            urls.append(sourceURL)
        }
        if let frontmostApp {
            urls.append(contentsOf: accessibilityPageURLs(of: frontmostApp))
        }
        return urls
    }

    static func accessibilityPageURLs(of app: NSRunningApplication) -> [String] {
        guard AXIsProcessTrusted() else { return [] }
        let application = AXUIElementCreateApplication(app.processIdentifier)
        var urls: [String] = []

        // The page that has the keyboard focus, together with the pages it is
        // embedded in. This is the reliable source in a split view.
        var ancestor = element(application, kAXFocusedUIElementAttribute)
        var remaining = maxAncestors
        while let current = ancestor, remaining > 0 {
            if let url = webAreaURL(current) { urls.append(url) }
            ancestor = element(current, kAXParentAttribute)
            remaining -= 1
        }

        guard let window = element(application, kAXFocusedWindowAttribute) else { return urls }

        // Safari reports the URL of the current tab as the window's document.
        if let document = value(window, kAXDocumentAttribute) as? String, !document.isEmpty {
            urls.append(document)
        }

        if urls.isEmpty, isBrowser(app) {
            urls.append(contentsOf: searchWebAreaURLs(in: window))
        }
        return urls
    }

    private static func isBrowser(_ app: NSRunningApplication) -> Bool {
        guard let bundleId = app.bundleIdentifier else { return false }
        return browserBundleIdPrefixes.contains { bundleId.hasPrefix($0) }
    }

    /// Breadth-first, because the web content of the current tab sits a few
    /// levels below the window, while a page itself can hold thousands of
    /// elements. The search does not descend into a page it has found.
    private static func searchWebAreaURLs(in window: AXUIElement) -> [String] {
        var urls: [String] = []
        var queue = [window]
        var index = 0
        while index < queue.count, index < maxSearchedElements {
            let current = queue[index]
            index += 1
            if isWebArea(current) {
                if let url = webAreaURL(current) { urls.append(url) }
                continue
            }
            if let children = value(current, kAXChildrenAttribute) as? [AXUIElement] {
                queue.append(contentsOf: children)
            }
        }
        return urls
    }

    private static func isWebArea(_ element: AXUIElement) -> Bool {
        (value(element, kAXRoleAttribute) as? String) == "AXWebArea"
    }

    private static func webAreaURL(_ element: AXUIElement) -> String? {
        guard isWebArea(element) else { return nil }
        let url = value(element, kAXURLAttribute)
        if let url = url as? URL { return url.absoluteString }
        return url as? String
    }

    private static func element(_ parent: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let value = value(parent, attribute),
              CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        return (value as! AXUIElement)
    }

    /// A browser that does not answer in time is treated as having no page,
    /// the monitor runs on the main thread and must not wait for it.
    private static func value(_ element: AXUIElement, _ attribute: String) -> AnyObject? {
        AXUIElementSetMessagingTimeout(element, messagingTimeout)
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value
    }
}
