import Foundation

/// Pure Swift modifier bitmasks matching Carbon HIToolbox `Events.h`.
///
/// Scoped inside `HotkeyModifiers` so files that import both `ChronoCore`
/// and `Carbon` do not collide with HIToolbox's global modifier constants.
public enum HotkeyModifiers {
    /// Matches HIToolbox `cmdKey` (`1 << 8`).
    public static let cmdKey: UInt32 = 256
    /// Matches HIToolbox `shiftKey` (`1 << 9`).
    public static let shiftKey: UInt32 = 512
    /// Matches HIToolbox `optionKey` (`1 << 11`).
    public static let optionKey: UInt32 = 2048
    /// Matches HIToolbox `controlKey` (`1 << 12`).
    public static let controlKey: UInt32 = 4096

    /// Bitmask containing all supported global hotkey modifiers.
    public static let supportedMask: UInt32 = cmdKey | shiftKey | optionKey | controlKey

    /// Bitmask of primary modifiers; a valid shortcut must include at least one.
    public static let primaryMask: UInt32 = cmdKey | optionKey | controlKey
}

public extension HotkeyShortcut {
    /// Human-readable macOS shortcut label using standard modifier order (`⌃⌥⇧⌘`).
    var displayString: String {
        HotkeyFormatter.displayString(for: self)
    }

    /// Whether the shortcut includes at least one primary modifier (`⌘`, `⌥`, or `⌃`).
    var isValid: Bool {
        HotkeyFormatter.isValid(self)
    }
}

public enum HotkeyFormatter {
    /// Formats a shortcut using canonical macOS modifier symbol order (`⌃`, `⌥`, `⇧`, `⌘`).
    public static func displayString(for shortcut: HotkeyShortcut) -> String {
        var result = ""
        if (shortcut.modifiers & HotkeyModifiers.controlKey) != 0 {
            result += "⌃"
        }
        if (shortcut.modifiers & HotkeyModifiers.optionKey) != 0 {
            result += "⌥"
        }
        if (shortcut.modifiers & HotkeyModifiers.shiftKey) != 0 {
            result += "⇧"
        }
        if (shortcut.modifiers & HotkeyModifiers.cmdKey) != 0 {
            result += "⌘"
        }
        result += keyLabel(for: shortcut.keyCode)
        return result
    }

    /// Maps macOS ANSI virtual key codes (`HIToolbox/Events.h`) to concise labels.
    public static func keyLabel(for keyCode: UInt32) -> String {
        if let label = keyLabels[keyCode] {
            return label
        }
        return "Key \(keyCode)"
    }

    /// Returns `true` only when at least one of Command, Option, or Control is held
    /// so bare keys or Shift-only combinations cannot hijack normal typing.
    public static func isValid(_ shortcut: HotkeyShortcut) -> Bool {
        (shortcut.modifiers & HotkeyModifiers.primaryMask) != 0
    }

    /// Builds a Carbon modifier bitmask matching HIToolbox `Events.h`.
    public static func carbonModifiers(
        command: Bool,
        option: Bool,
        control: Bool,
        shift: Bool
    ) -> UInt32 {
        var mask: UInt32 = 0
        if command { mask |= HotkeyModifiers.cmdKey }
        if option { mask |= HotkeyModifiers.optionKey }
        if control { mask |= HotkeyModifiers.controlKey }
        if shift { mask |= HotkeyModifiers.shiftKey }
        return mask
    }

    private static let keyLabels: [UInt32: String] = [
        // ANSI letters (A–Z)
        0: "A",
        1: "S",
        2: "D",
        3: "F",
        4: "H",
        5: "G",
        6: "Z",
        7: "X",
        8: "C",
        9: "V",
        11: "B",
        12: "Q",
        13: "W",
        14: "E",
        15: "R",
        16: "Y",
        17: "T",
        31: "O",
        32: "U",
        34: "I",
        35: "P",
        37: "L",
        38: "J",
        40: "K",
        45: "N",
        46: "M",
        // ANSI digits (0–9)
        18: "1",
        19: "2",
        20: "3",
        21: "4",
        22: "6",
        23: "5",
        25: "9",
        26: "7",
        28: "8",
        29: "0",
        // Common ANSI punctuation
        24: "=",
        27: "-",
        30: "]",
        33: "[",
        39: "'",
        41: ";",
        42: "\\",
        43: ",",
        44: "/",
        47: ".",
        50: "`",
        // Editing and navigation keys
        36: "Return",
        48: "Tab",
        49: "Space",
        51: "Delete",
        53: "Esc",
        76: "Enter",
        117: "Fwd Del",
        123: "←",
        124: "→",
        125: "↓",
        126: "↑",
        // Function keys (F1–F12)
        122: "F1",
        120: "F2",
        99: "F3",
        118: "F4",
        96: "F5",
        97: "F6",
        98: "F7",
        100: "F8",
        101: "F9",
        109: "F10",
        103: "F11",
        111: "F12"
    ]
}
