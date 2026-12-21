import AppKit
import Foundation
import Carbon.HIToolbox

enum Preferences {
    private static let defaults = UserDefaults.standard

    static var hotKeyCode: UInt32 {
        get {
            defaults.object(forKey: "hotKeyCode") != nil
                ? UInt32(defaults.integer(forKey: "hotKeyCode"))
                : UInt32(kVK_ANSI_V)
        }
        set { defaults.set(Int(newValue), forKey: "hotKeyCode") }
    }

    static var hotKeyModifiers: UInt32 {
        get {
            defaults.object(forKey: "hotKeyModifiers") != nil
                ? UInt32(defaults.integer(forKey: "hotKeyModifiers"))
                : UInt32(cmdKey | shiftKey)
        }
        set { defaults.set(Int(newValue), forKey: "hotKeyModifiers") }
    }

    /// Global hotkey that opens the menu in plain-text paste mode.
    /// `nil` when unset — the hotkey is disabled until the user records one.
    static var plainTextHotKeyCode: UInt32? {
        get {
            defaults.object(forKey: "plainTextHotKeyCode") != nil
                ? UInt32(defaults.integer(forKey: "plainTextHotKeyCode"))
                : nil
        }
        set {
            if let newValue {
                defaults.set(Int(newValue), forKey: "plainTextHotKeyCode")
            } else {
                defaults.removeObject(forKey: "plainTextHotKeyCode")
            }
        }
    }

    static var plainTextHotKeyModifiers: UInt32 {
        get { UInt32(defaults.integer(forKey: "plainTextHotKeyModifiers")) }
        set { defaults.set(Int(newValue), forKey: "plainTextHotKeyModifiers") }
    }

    static var isPlainTextHotKeyEnabled: Bool {
        plainTextHotKeyCode != nil && plainTextHotKeyModifiers != 0
    }

    enum SortOrder: String, CaseIterable {
        case newest
        case mostUsed

        var displayName: String {
            switch self {
            case .newest: return "Newest First"
            case .mostUsed: return "Most Used"
            }
        }
    }

    enum IconStyle: String, CaseIterable {
        case shown
        case hidden

        var displayName: String {
            switch self {
            case .shown: return "Shown"
            case .hidden: return "Hidden"
            }
        }
    }

    enum MenuNumberShortcutModifier: String, CaseIterable {
        case none
        case command
        case control
        case shift

        var displayName: String {
            switch self {
            case .none: return "None"
            case .command: return "Command + Number"
            case .control: return "Control + Number"
            case .shift: return "Shift + Number"
            }
        }

        var modifierFlags: NSEvent.ModifierFlags {
            switch self {
            case .none: return []
            case .command: return .command
            case .control: return .control
            case .shift: return .shift
            }
        }
    }

    /// Modifier held while selecting a menu item (click or number shortcut)
    /// to paste the item as plain text, stripping rich formatting.
    enum PlainTextPasteModifier: String, CaseIterable {
        case none
        case option
        case command
        case control
        case shift

        var displayName: String {
            switch self {
            case .none: return "None"
            case .option: return "Option (⌥)"
            case .command: return "Command (⌘)"
            case .control: return "Control (⌃)"
            case .shift: return "Shift (⇧)"
            }
        }

        var modifierFlags: NSEvent.ModifierFlags {
            switch self {
            case .none: return []
            case .option: return .option
            case .command: return .command
            case .control: return .control
            case .shift: return .shift
            }
        }
    }

    static var launchAtLogin: Bool {
        get { defaults.bool(forKey: "launchAtLogin") }
        set { defaults.set(newValue, forKey: "launchAtLogin") }
    }

    static var maxHistory: Int {
        get {
            let val = defaults.integer(forKey: "maxHistory")
            return val > 0 ? val : 100
        }
        set { defaults.set(newValue, forKey: "maxHistory") }
    }

    static var sortOrder: SortOrder {
        get { SortOrder(rawValue: defaults.string(forKey: "sortOrder") ?? "") ?? .newest }
        set { defaults.set(newValue.rawValue, forKey: "sortOrder") }
    }

    static var iconStyle: IconStyle {
        get { IconStyle(rawValue: defaults.string(forKey: "iconStyle") ?? "") ?? .shown }
        set { defaults.set(newValue.rawValue, forKey: "iconStyle") }
    }

    static var menuNumberShortcutModifier: MenuNumberShortcutModifier {
        get { MenuNumberShortcutModifier(rawValue: defaults.string(forKey: "menuNumberShortcutModifier") ?? "") ?? .none }
        set { defaults.set(newValue.rawValue, forKey: "menuNumberShortcutModifier") }
    }

    static var plainTextPasteModifier: PlainTextPasteModifier {
        get { PlainTextPasteModifier(rawValue: defaults.string(forKey: "plainTextPasteModifier") ?? "") ?? .option }
        set { defaults.set(newValue.rawValue, forKey: "plainTextPasteModifier") }
    }

    static var inlineItemCount: Int {
        get {
            let val = defaults.integer(forKey: "inlineItemCount")
            return val > 0 ? val : 10
        }
        set { defaults.set(newValue, forKey: "inlineItemCount") }
    }

    static var folderCount: Int {
        get {
            let val = defaults.integer(forKey: "folderCount")
            return val > 0 ? val : 4
        }
        set { defaults.set(newValue, forKey: "folderCount") }
    }

    static var itemsPerFolder: Int {
        get {
            let val = defaults.integer(forKey: "itemsPerFolder")
            return val > 0 ? val : 9
        }
        set { defaults.set(newValue, forKey: "itemsPerFolder") }
    }

    static var totalFolderItems: Int {
        folderCount * itemsPerFolder
    }

    static var menuCharacterCount: Int {
        get {
            let val = defaults.integer(forKey: "menuCharacterCount")
            return val > 0 ? val : 50
        }
        set { defaults.set(newValue, forKey: "menuCharacterCount") }
    }

    static var pastingMovesToTop: Bool {
        get {
            defaults.object(forKey: "pastingMovesToTop") == nil ? true : defaults.bool(forKey: "pastingMovesToTop")
        }
        set { defaults.set(newValue, forKey: "pastingMovesToTop") }
    }

    static var tooltipLength: Int {
        get {
            let val = defaults.integer(forKey: "tooltipLength")
            return val > 0 ? val : 200
        }
        set { defaults.set(newValue, forKey: "tooltipLength") }
    }

    static var showInlineImages: Bool {
        get {
            defaults.object(forKey: "showInlineImages") == nil ? true : defaults.bool(forKey: "showInlineImages")
        }
        set { defaults.set(newValue, forKey: "showInlineImages") }
    }

    static var ignoredApps: [String] {
        get { defaults.stringArray(forKey: "ignoredApps") ?? [] }
        set { defaults.set(newValue, forKey: "ignoredApps") }
    }

    /// Skips content that its app marked as concealed (passwords) or
    /// transient (temporary values), on by default.
    static var ignoreConcealedContent: Bool {
        get {
            defaults.object(forKey: "ignoreConcealedContent") == nil ? true : defaults.bool(forKey: "ignoreConcealedContent")
        }
        set { defaults.set(newValue, forKey: "ignoreConcealedContent") }
    }

    /// URL patterns of pages whose clipboard changes are not kept,
    /// see `IgnoredPageMatcher` for how a pattern is read.
    static var ignoredPages: [String] {
        get { defaults.stringArray(forKey: "ignoredPages") ?? [] }
        set { defaults.set(newValue, forKey: "ignoredPages") }
    }
}
