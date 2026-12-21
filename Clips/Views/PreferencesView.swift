import SwiftUI
import ServiceManagement
import UniformTypeIdentifiers

private struct WindowHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct PreferencesView: View {
    enum Tab: CaseIterable {
        case general, appearance, history, ignoredApps, ignoredPages

        var label: String {
            switch self {
            case .general: "General"
            case .appearance: "Appearance"
            case .history: "History"
            case .ignoredApps: "Ignored Apps"
            case .ignoredPages: "Ignored Pages"
            }
        }
        var icon: String {
            switch self {
            case .general: "gear"
            case .appearance: "paintbrush"
            case .history: "clock"
            case .ignoredApps: "xmark.app"
            case .ignoredPages: "network.slash"
            }
        }
    }

    @State private var selectedTab: Tab = .general

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(Tab.allCases, id: \.self) { tab in
                    PrefsTabButton(tab: tab, isSelected: selectedTab == tab) {
                        selectedTab = tab
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
            .padding(.bottom, 6)

            Divider()

            switch selectedTab {
            case .general:
                GeneralTab()
            case .appearance:
                AppearanceTab()
            case .history:
                HistoryTab()
                    .frame(minHeight: 400)
            case .ignoredApps:
                IgnoredAppsTab()
                    .frame(minHeight: 400)
            case .ignoredPages:
                IgnoredPagesTab()
                    .frame(minHeight: 400)
            }
        }
        .frame(width: 560)
        .background(GeometryReader { geo in
            Color.clear.preference(key: WindowHeightKey.self, value: geo.size.height)
        })
        .onPreferenceChange(WindowHeightKey.self) { height in
            guard height > 0 else { return }
            DispatchQueue.main.async {
                guard let window = NSApp.windows.first(where: { $0.title == "Clips Preferences" }) else { return }
                let currentSize = window.contentView?.frame.size ?? .zero
                guard abs(currentSize.height - height) > 2 else { return }

                let currentFrame = window.frame
                let targetContentRect = NSRect(origin: .zero, size: CGSize(width: currentSize.width, height: height))
                let targetFrameSize = window.frameRect(forContentRect: targetContentRect).size
                let deltaHeight = targetFrameSize.height - currentFrame.height

                var targetFrame = currentFrame
                targetFrame.size = targetFrameSize
                targetFrame.origin.y -= deltaHeight

                window.setFrame(targetFrame, display: true)
            }
        }
    }
}

private struct PrefsTabButton: View {
    let tab: PreferencesView.Tab
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: tab.icon)
                    .font(.system(size: 18))
                    .frame(height: 24)
                Text(tab.label)
                    .font(.system(size: 11))
            }
            .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.accentColor.opacity(0.12) : Color.clear)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - General

private struct GeneralTab: View {
    @AppStorage("launchAtLogin") private var launchAtLogin = false
    @AppStorage("maxHistory") private var maxHistory = 100
    @AppStorage("sortOrder") private var sortOrder = "newest"
    @AppStorage("pastingMovesToTop") private var pastingMovesToTop = true
    @AppStorage("ignoreConcealedContent") private var ignoreConcealedContent = true
    @AppStorage("menuNumberShortcutModifier") private var menuNumberShortcutModifier = Preferences.MenuNumberShortcutModifier.none.rawValue
    @AppStorage("plainTextPasteModifier") private var plainTextPasteModifier = Preferences.PlainTextPasteModifier.option.rawValue

    var body: some View {
        VStack(spacing: 0) {
            AccessibilityWarning()
            generalForm
        }
    }

    private var generalForm: some View {
        Form {
            Toggle("Launch at login", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { _, newValue in
                    toggleLoginItem(enabled: newValue)
                }

            LabeledContent("Max history:") {
                HStack(spacing: 8) {
                    TextField("", value: $maxHistory, format: .number)
                        .frame(maxWidth: 80)
                    Stepper("", value: $maxHistory, in: 10...10000, step: 10)
                        .labelsHidden()
                }
            }

            Picker("Sort order:", selection: $sortOrder) {
                Text("Newest First").tag("newest")
                Text("Most Used").tag("mostUsed")
            }
            .pickerStyle(.menu)

            Toggle("Pasting moves item to top", isOn: $pastingMovesToTop)

            Toggle("Ignore passwords and temporary content", isOn: $ignoreConcealedContent)

            Text("Skips copies that an app marks as concealed or transient, as password managers do")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 340, alignment: .leading)

            Divider()

            LabeledContent("Paste:") {
                ShortcutRecorderView(
                    load: { (Preferences.hotKeyCode, Preferences.hotKeyModifiers) },
                    store: { code, mods in
                        Preferences.hotKeyCode = code ?? Preferences.hotKeyCode
                        Preferences.hotKeyModifiers = mods
                        NotificationCenter.default.post(name: .hotKeyDidChange, object: nil)
                    }
                )
            }

            LabeledContent("Paste as plain text:") {
                ShortcutRecorderView(
                    allowsClear: true,
                    load: { (Preferences.plainTextHotKeyCode, Preferences.plainTextHotKeyModifiers) },
                    store: { code, mods in
                        Preferences.plainTextHotKeyCode = code
                        Preferences.plainTextHotKeyModifiers = mods
                        NotificationCenter.default.post(name: .hotKeyDidChange, object: nil)
                    }
                )
            }

            Picker("Select item:", selection: $menuNumberShortcutModifier) {
                ForEach(Preferences.MenuNumberShortcutModifier.allCases, id: \.self) { modifier in
                    Text(modifier.displayName).tag(modifier.rawValue)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: menuNumberShortcutModifier) { _, _ in
                NotificationCenter.default.post(name: .menuShortcutPreferencesDidChange, object: nil)
            }

            Picker("Plain text modifier:", selection: $plainTextPasteModifier) {
                ForEach(Preferences.PlainTextPasteModifier.allCases, id: \.self) { modifier in
                    Text(modifier.displayName).tag(modifier.rawValue)
                }
            }
            .pickerStyle(.menu)

            Text("Hold this key while selecting an item to paste it as plain text")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 340, alignment: .leading)

            Divider()
          
#if !APP_STORE
            // The App Store updates its own builds, which do not include Sparkle.
            Button("Check for Updates…") {
              (NSApp.delegate as? AppDelegate)?.checkForUpdates(nil)
            }
#endif

            HStack {
              Text("Version:")
              Text(AppDelegate.appVersionString)
                .foregroundStyle(.secondary)
            }
          
        }
        .padding()
    }

    private func toggleLoginItem(enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("Login item toggle failed: \(error)")
        }
    }
}

// MARK: - Appearance

private struct AppearanceTab: View {
    @AppStorage("iconStyle") private var iconStyle = "shown"
    @AppStorage("inlineItemCount") private var inlineItemCount = 10
    @AppStorage("folderCount") private var folderCount = 4
    @AppStorage("itemsPerFolder") private var itemsPerFolder = 9
    @AppStorage("menuCharacterCount") private var menuCharacterCount = 50
    @AppStorage("tooltipLength") private var tooltipLength = 200
    @AppStorage("showInlineImages") private var showInlineImages = true

    var body: some View {
        Form {
            Picker("Status icon:", selection: $iconStyle) {
                Text("Shown").tag("shown")
                Text("Hidden").tag("hidden")
            }
            .pickerStyle(.menu)

            HStack {
                Text("Items inline:")
                TextField("", value: $inlineItemCount, format: .number)
                    .frame(width: 60)
                Stepper("", value: $inlineItemCount, in: 1...30)
                    .labelsHidden()
            }

            HStack {
                Text("Number of groups:")
                TextField("", value: $folderCount, format: .number)
                    .frame(width: 60)
                Stepper("", value: $folderCount, in: 0...10)
                    .labelsHidden()
            }

            HStack {
                Text("Items per group:")
                TextField("", value: $itemsPerFolder, format: .number)
                    .frame(width: 60)
                Stepper("", value: $itemsPerFolder, in: 1...30)
                    .labelsHidden()
            }

            HStack {
                Text("Characters in menu:")
                TextField("", value: $menuCharacterCount, format: .number)
                    .frame(width: 60)
                Stepper("", value: $menuCharacterCount, in: 10...500)
                    .labelsHidden()
            }

            HStack {
                Text("Tooltip length:")
                TextField("", value: $tooltipLength, format: .number)
                    .frame(width: 60)
                Stepper("", value: $tooltipLength, in: 0...2000, step: 50)
                    .labelsHidden()
            }

            Toggle("Show inline images", isOn: $showInlineImages)
        }
        .padding()
    }
}

// MARK: - History

private struct HistoryTab: View {
    @State private var entries: [ClipboardEntry] = []
    @State private var searchText = ""

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search history...", text: $searchText)
                    .textFieldStyle(.plain)
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(6)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(6)

            List {
                ForEach(filteredEntries, id: \.objectID) { entry in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title)
                                .lineLimit(1)
                            HStack(spacing: 8) {
                                if let app = entry.sourceAppName {
                                    Text(app)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Text(entry.createdAt, style: .relative)
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                if entry.useCount > 0 {
                                    Text("used \(entry.useCount)x")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                        Spacer()
                        Button {
                            copyToClipboard(entry)
                        } label: {
                            Image(systemName: "doc.on.doc")
                        }
                        .buttonStyle(.borderless)
                        .help("Copy to clipboard")

                        Button {
                            deleteEntry(entry)
                        } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.borderless)
                        .help("Delete")
                    }
                }
            }

            HStack {
                Text("\(entries.count) entries")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
        .padding()
        .onAppear { loadEntries() }
        .onDisappear { clearLoadedEntries() }
    }

    private var filteredEntries: [ClipboardEntry] {
        guard !searchText.isEmpty else { return entries }
        return entries.filter { $0.title.localizedCaseInsensitiveContains(searchText) }
    }

    private func loadEntries() {
        let request = ClipboardEntry.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: false)]
        request.relationshipKeyPathsForPrefetching = []
        request.propertiesToFetch = ["title", "createdAt", "useCount", "sourceAppName", "isPinned"]
        request.returnsObjectsAsFaults = false
        entries = (try? PersistenceController.shared.context.fetch(request)) ?? []
    }

    private func copyToClipboard(_ entry: ClipboardEntry) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        for rep in entry.representationSet {
            pasteboard.setData(rep.data, forType: NSPasteboard.PasteboardType(rep.typeIdentifier))
        }
    }

    private func deleteEntry(_ entry: ClipboardEntry) {
        let context = PersistenceController.shared.context
        context.delete(entry)
        PersistenceController.shared.save()
        loadEntries()
    }

    private func clearLoadedEntries() {
        let context = PersistenceController.shared.context
        for entry in entries {
            context.refresh(entry, mergeChanges: false)
        }
        entries = []
        searchText = ""
    }
}

// MARK: - Ignored Apps

private struct IgnoredAppsTab: View {
    @State private var ignoredApps: [String] = Preferences.ignoredApps

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Clipboard changes from these apps will be ignored:")
                .font(.callout)
                .foregroundStyle(.secondary)

            List {
                ForEach(ignoredApps, id: \.self) { bundleId in
                    HStack {
                        if let icon = appIcon(for: bundleId) {
                            Image(nsImage: icon)
                                .resizable()
                                .frame(width: 20, height: 20)
                        }
                        Text(appName(for: bundleId) ?? bundleId)
                        Spacer()
                        if appName(for: bundleId) != nil {
                            Text(bundleId)
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                        Button {
                            if let idx = ignoredApps.firstIndex(of: bundleId) {
                                ignoredApps.remove(at: idx)
                                Preferences.ignoredApps = ignoredApps
                            }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            .frame(minHeight: 120)

            HStack {
                Button("Add App...") {
                    pickApplication()
                }
                Spacer()
            }
        }
        .padding()
    }

    private func pickApplication() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.begin { response in
            guard response == .OK,
                  let url = panel.url,
                  let bundle = Bundle(url: url),
                  let bundleId = bundle.bundleIdentifier,
                  !ignoredApps.contains(bundleId)
            else { return }
            ignoredApps.append(bundleId)
            Preferences.ignoredApps = ignoredApps
        }
    }

    private func appName(for bundleId: String) -> String? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else { return nil }
        return Bundle(url: url)?.infoDictionary?["CFBundleName"] as? String
            ?? FileManager.default.displayName(atPath: url.path)
    }

    private func appIcon(for bundleId: String) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}

// MARK: - Ignored Pages

private struct IgnoredPagesTab: View {
    /// Password pages of the common browsers and password managers.
    private static let passwordPages = [
        "passwords.google.com",
        "chrome://password-manager",
        "about:logins",
        "1password.com",
        "vault.bitwarden.com",
    ]

    @State private var ignoredPages: [String] = Preferences.ignoredPages
    @State private var newPage = ""
    @ObservedObject private var permission = AccessibilityPermission.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Clipboard changes made in a browser on these pages will be ignored:")
                .font(.callout)
                .foregroundStyle(.secondary)

            List {
                ForEach(ignoredPages, id: \.self) { page in
                    HStack {
                        Image(systemName: "globe")
                            .foregroundStyle(.secondary)
                        Text(page)
                        Spacer()
                        Button {
                            ignoredPages.removeAll { $0 == page }
                            Preferences.ignoredPages = ignoredPages
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            .frame(minHeight: 120)

            HStack {
                TextField("passwords.google.com", text: $newPage)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { add(newPage) }
                Button("Add") { add(newPage) }
                    .disabled(newPage.trimmingCharacters(in: .whitespaces).isEmpty)
                Button("Add Password Pages") {
                    Self.passwordPages.forEach { add($0) }
                }
                .disabled(Self.passwordPages.allSatisfy(ignoredPages.contains))
            }

            Text("A domain such as 1password.com also covers its subdomains, and example.com/vault only covers that part of the site. Start with a scheme to cover browser pages, for example chrome://password-manager or about:logins.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if !permission.isGranted {
                HStack(alignment: .top) {
                    Label("Without the Accessibility permission only Chromium browsers (Chrome, Dia, Arc...) report the page, and not for every copy. Safari needs the permission.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Open Settings…") { permission.openSettings() }
                }
            }
        }
        .padding()
    }

    private func add(_ page: String) {
        let page = page.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !page.isEmpty else { return }
        if !ignoredPages.contains(page) {
            ignoredPages.append(page)
            Preferences.ignoredPages = ignoredPages
        }
        if page == newPage.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            newPage = ""
        }
    }
}

// MARK: - Accessibility

/// Shown at the top of General while Clips cannot paste or read browser pages.
private struct AccessibilityWarning: View {
    @ObservedObject private var permission = AccessibilityPermission.shared

    var body: some View {
        if !permission.isGranted {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.title2)
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Clips needs Accessibility access")
                            .font(.headline)
                        Text("Without it, selecting an item only copies it, and Ignored Pages cannot see Safari pages.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Button("Open Settings…") { permission.openSettings() }
                        .buttonStyle(.borderedProminent)
                        .help("Privacy & Security → " + AccessibilityPermission.pane)
                }
                Divider()
                Text("Privacy & Security → " + AccessibilityPermission.pane)
                    .font(.callout.weight(.medium))
                if AccessibilityPermission.supportsDrag {
                    RemovePreviousEntry()
                        .font(.callout)
                    Text("Then drag Clips to the list. If access still fails, quit and reopen Clips.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Allow access for Clips. If access still fails, check the app path below and reopen Clips.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Text(Bundle.main.bundlePath)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button("Reveal in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                    }
                }
            }
            .padding(12)
            .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            .padding([.horizontal, .top])
        }
    }
}
