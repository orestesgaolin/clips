import AppKit
import ApplicationServices
import Combine

/// Whether Clips may paste (post ⌘V) and read the address of browser pages.
/// Both need the Accessibility permission, which the user can grant or revoke
/// at any time in System Settings, so the state is polled.
/// Use it on the main thread only, as AppKit code does.
final class AccessibilityPermission: ObservableObject {
    static let shared = AccessibilityPermission()

    @Published private(set) var isGranted = AXIsProcessTrusted()

    private var timer: Timer?
    private let helper = MainActor.assumeIsolated { PermissionHelper() }

    /// The name of the list in System Settings › Privacy & Security.
    static var pane: String {
        if #available(macOS 27.3, *) { return "Accessibility" }
        if #available(macOS 27, *) { return "Device Control and Data Access" }
        return "Accessibility"
    }

    /// From macOS 27.3 the list no longer accepts an app dropped onto it.
    static var supportsDrag: Bool {
        if #available(macOS 27.3, *) { return false }
        return true
    }

    private init() {}

    func startMonitoring() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func refresh() {
        let granted = AXIsProcessTrusted()
        if granted { MainActor.assumeIsolated { helper.dismiss() } }
        guard granted != isGranted else { return }
        isGranted = granted
        NotificationCenter.default.post(name: .accessibilityPermissionDidChange, object: nil)
    }

    /// Opens the list in System Settings, with the app icon beside it to drag in.
    func openSettings() {
        refresh()
        guard !isGranted else { return }
        if Self.supportsDrag { MainActor.assumeIsolated { helper.show() } }
        NSWorkspace.shared.open(
            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        )
    }
}

extension Notification.Name {
    static let accessibilityPermissionDidChange = Notification.Name("AccessibilityPermissionDidChange")
}
