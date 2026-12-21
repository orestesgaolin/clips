import AppKit
import SwiftUI

/// A panel with the Clips icon that follows the System Settings window, so the
/// app can be dragged into the Accessibility list. It never takes keyboard focus.
@MainActor
final class PermissionHelper {
    private var panel: NSPanel?
    private var tracking: Task<Void, Never>?

    func dismiss() {
        tracking?.cancel()
        tracking = nil
        panel?.orderOut(nil)
        panel = nil
    }

    func show() {
        dismiss()
        let window = NSPanel(
            contentRect: NSRect(origin: .zero, size: DragAppIcon.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .floating
        window.isMovable = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.contentView = NSHostingView(rootView: DragAppIcon { [weak self] in self?.dismiss() })
        panel = window
        tracking = Task { [weak self, weak window] in
            let deadline = ContinuousClock.now + .seconds(120)
            var trackedID: CGWindowID?
            while !Task.isCancelled, ContinuousClock.now < deadline, let window, self?.panel === window {
                let target = Self.target(tracking: trackedID)
                trackedID = target?.id
                let delay: Int
                if let target {
                    let moved = window.frame.origin != target.origin
                    if moved { window.setFrameOrigin(target.origin) }
                    if !window.isVisible { window.orderFrontRegardless() }
                    delay = moved ? 33 : 120
                } else {
                    if window.isVisible { window.orderOut(nil) }
                    delay = 250
                }
                do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
            }
            if let window, self?.panel === window { self?.dismiss() }
        }
    }

    private static func target(tracking id: CGWindowID?) -> (id: CGWindowID, origin: CGPoint)? {
        let workspace = NSWorkspace.shared
        guard let app = workspace.frontmostApplication,
              app.bundleIdentifier == "com.apple.systempreferences",
              let anchor = SettingsWindowAnchor.find(owner: app.processIdentifier, tracking: id)
        else { return nil }

        let screens = NSScreen.screens
        guard let primary = screens.first,
              let origin = anchor.origin(
                  panel: DragAppIcon.size,
                  primaryTop: primary.frame.maxY,
                  visibleFrames: screens.map(\.visibleFrame)
              )
        else { return nil }
        return (anchor.id, origin)
    }
}

struct RemovePreviousEntry: View {
    var body: some View {
        Text("If Clips is listed, select it and click \(Image(systemName: "minus.square")) to remove it.")
            .accessibilityLabel("If Clips is listed, select it and click the minus button to remove it.")
    }
}

private struct DragAppIcon: View {
    static let size = CGSize(width: 220, height: 144)
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                RemovePreviousEntry()
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: close) { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Close")
            }
            Divider()
            HStack(spacing: 10) {
                AppFileIcon()
                    .frame(width: 64, height: 64)
                    .accessibilityLabel("Drag Clips into the list of apps")
                Text("Drag Clips to the list.")
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(13)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }
}

/// System Settings needs a reference to the running bundle itself. SwiftUI's
/// file providers could copy the app to a temporary drag folder instead.
private struct AppFileIcon: NSViewRepresentable {
    func makeNSView(context: Context) -> Icon {
        let view = Icon()
        view.image = NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
        view.imageScaling = .scaleProportionallyUpOrDown
        return view
    }

    func updateNSView(_ view: Icon, context: Context) {}

    final class Icon: NSImageView, NSDraggingSource {
        override var intrinsicContentSize: NSSize {
            NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) {}
        override func mouseDragged(with event: NSEvent) {
            let item = NSDraggingItem(pasteboardWriter: Bundle.main.bundleURL as NSURL)
            item.setDraggingFrame(bounds, contents: image)
            beginDraggingSession(with: [item], event: event, source: self)
        }

        func draggingSession(
            _ session: NSDraggingSession,
            sourceOperationMaskFor context: NSDraggingContext
        ) -> NSDragOperation {
            .copy
        }
    }
}

/// Window bounds are readable before the Accessibility permission is granted.
/// Only the geometry of the Settings window is read, not its image or title.
struct SettingsWindowAnchor {
    let id: CGWindowID
    let bounds: CGRect

    static func find(owner: pid_t, tracking id: CGWindowID?) -> Self? {
        let options: CGWindowListOption =
            id == nil ? [.optionOnScreenOnly, .excludeDesktopElements] : .optionIncludingWindow
        guard let windows = CGWindowListCopyWindowInfo(options, id ?? kCGNullWindowID) as? [[String: Any]]
        else { return nil }
        return select(owner: owner, windows: windows)
    }

    /// The main window, not a smaller sheet or popover of System Settings.
    static func select(owner: pid_t, windows: [[String: Any]]) -> Self? {
        var result: Self?
        for entry in windows {
            guard entry[kCGWindowOwnerPID as String] as? pid_t == owner,
                  entry[kCGWindowLayer as String] as? Int == 0,
                  entry[kCGWindowIsOnscreen as String] as? Bool == true,
                  let id = entry[kCGWindowNumber as String] as? CGWindowID,
                  let raw = entry[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: raw),
                  rect.width >= 400, rect.height >= 250
            else { continue }
            if let current = result, current.bounds.area >= rect.area { continue }
            result = Self(id: id, bounds: rect)
        }
        return result
    }

    func origin(panel: CGSize, primaryTop: CGFloat, visibleFrames: [CGRect]) -> CGPoint? {
        // Quartz measures down from the top of the primary display, AppKit up.
        let settings = CGRect(
            x: bounds.minX,
            y: primaryTop - bounds.maxY,
            width: bounds.width,
            height: bounds.height
        )
        guard let screen = visibleFrames.max(by: {
            $0.intersection(settings).area < $1.intersection(settings).area
        }), screen.intersection(settings).area > 0
        else { return nil }

        let gap: CGFloat = 10
        let safe = screen.insetBy(dx: gap, dy: gap)
        let middleY = min(max(settings.midY - panel.height / 2, safe.minY), safe.maxY - panel.height)
        let right = settings.maxX + gap
        let left = settings.minX - gap - panel.width
        if right + panel.width <= safe.maxX { return CGPoint(x: right, y: middleY) }
        if left >= safe.minX { return CGPoint(x: left, y: middleY) }

        // With little horizontal space, line up with the edge of the list.
        let x = min(max(settings.maxX - panel.width, safe.minX), safe.maxX - panel.width)
        let below = settings.minY - gap - panel.height
        let above = settings.maxY + gap
        if below >= safe.minY { return CGPoint(x: x, y: below) }
        if above + panel.height <= safe.maxY { return CGPoint(x: x, y: above) }

        // A zoomed window leaves no space outside it. Keep the list clear.
        return CGPoint(x: max(settings.minX + gap, safe.minX), y: middleY)
    }
}

private extension CGRect {
    var area: CGFloat { isNull ? 0 : width * height }
}
