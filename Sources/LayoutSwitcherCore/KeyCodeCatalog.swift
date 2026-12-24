import Foundation

/// Standard macOS virtual key codes (Carbon HIToolbox Events.h compatible).
public enum VirtualKeyCode {
    public static let a: UInt16 = 0x00
    public static let s: UInt16 = 0x01
    public static let d: UInt16 = 0x02
    public static let f: UInt16 = 0x03
    public static let h: UInt16 = 0x04
    public static let g: UInt16 = 0x05
    public static let z: UInt16 = 0x06
    public static let x: UInt16 = 0x07
    public static let c: UInt16 = 0x08
    public static let v: UInt16 = 0x09
    public static let b: UInt16 = 0x0B
    public static let q: UInt16 = 0x0C
    public static let w: UInt16 = 0x0D
    public static let e: UInt16 = 0x0E
    public static let r: UInt16 = 0x0F
    public static let y: UInt16 = 0x10
    public static let t: UInt16 = 0x11
    public static let one: UInt16 = 0x12
    public static let two: UInt16 = 0x13
    public static let three: UInt16 = 0x14
    public static let four: UInt16 = 0x15
    public static let six: UInt16 = 0x16
    public static let five: UInt16 = 0x17
    public static let equal: UInt16 = 0x18
    public static let nine: UInt16 = 0x19
    public static let seven: UInt16 = 0x1A
    public static let minus: UInt16 = 0x1B
    public static let eight: UInt16 = 0x1C
    public static let zero: UInt16 = 0x1D
    public static let rightBracket: UInt16 = 0x1E
    public static let o: UInt16 = 0x1F
    public static let u: UInt16 = 0x20
    public static let leftBracket: UInt16 = 0x21
    public static let i: UInt16 = 0x22
    public static let p: UInt16 = 0x23
    public static let returnKey: UInt16 = 0x24
    public static let l: UInt16 = 0x25
    public static let j: UInt16 = 0x26
    public static let quote: UInt16 = 0x27
    public static let k: UInt16 = 0x28
    public static let semicolon: UInt16 = 0x29
    public static let backslash: UInt16 = 0x2A
    public static let comma: UInt16 = 0x2B
    public static let slash: UInt16 = 0x2C
    public static let n: UInt16 = 0x2D
    public static let m: UInt16 = 0x2E
    public static let period: UInt16 = 0x2F
    public static let tab: UInt16 = 0x30
    public static let space: UInt16 = 0x31
    public static let grave: UInt16 = 0x32
    public static let delete: UInt16 = 0x33
    public static let escape: UInt16 = 0x35

    // Modifier virtual key codes
    public static let rightCommand: UInt16 = 0x36 // 54
    public static let leftCommand: UInt16 = 0x37  // 55
    public static let leftShift: UInt16 = 0x38    // 56
    public static let capsLock: UInt16 = 0x39     // 57
    public static let leftOption: UInt16 = 0x3A   // 58
    public static let leftControl: UInt16 = 0x3B  // 59
    public static let rightShift: UInt16 = 0x3C   // 60
    public static let rightOption: UInt16 = 0x3D  // 61
    public static let rightControl: UInt16 = 0x3E // 62
    public static let functionKey: UInt16 = 0x3F  // 63 (Globe / Fn)

    // Function & navigation keys
    public static let f1: UInt16 = 0x7A
    public static let f2: UInt16 = 0x78
    public static let f3: UInt16 = 0x63
    public static let f4: UInt16 = 0x76
    public static let f5: UInt16 = 0x60
    public static let f6: UInt16 = 0x61
    public static let f7: UInt16 = 0x62
    public static let f8: UInt16 = 0x64
    public static let f9: UInt16 = 0x65
    public static let f10: UInt16 = 0x6D
    public static let f11: UInt16 = 0x67
    public static let f12: UInt16 = 0x6F
    public static let f13: UInt16 = 0x69
    public static let f14: UInt16 = 0x6B
    public static let f15: UInt16 = 0x71
    public static let f16: UInt16 = 0x6A
    public static let f17: UInt16 = 0x40
    public static let f18: UInt16 = 0x4F
    public static let f19: UInt16 = 0x50
    public static let f20: UInt16 = 0x5A

    public static let leftArrow: UInt16 = 0x7B
    public static let rightArrow: UInt16 = 0x7C
    public static let downArrow: UInt16 = 0x7D
    public static let upArrow: UInt16 = 0x7E
    public static let forwardDelete: UInt16 = 0x75

    public static func isModifierKeyCode(_ keyCode: UInt16) -> Bool {
        switch keyCode {
        case leftCommand, rightCommand,
             leftShift, rightShift,
             leftOption, rightOption,
             leftControl, rightControl,
             capsLock, functionKey:
            return true
        default:
            return false
        }
    }

    /// Returns true for alphabet, digit, and punctuation/symbol keys (excluding Return, Space, Tab, Delete, Esc, arrows, and F-keys).
    public static func isCountableTextKey(_ keyCode: UInt16) -> Bool {
        switch keyCode {
        case a, b, c, d, e, f, g, h, i, j, k, l, m,
             n, o, p, q, r, s, t, u, v, w, x, y, z,
             zero, one, two, three, four, five, six, seven, eight, nine,
             equal, minus, rightBracket, leftBracket, quote, semicolon,
             backslash, comma, slash, period, grave,
             0x0A, // ISO Section (§ / ±)
             0x41, 0x43, 0x45, 0x4B, 0x4E, 0x51, // Numpad . * + / - =
             0x52, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58, 0x59, 0x5B, 0x5C: // Numpad 0..9
            return true
        default:
            return false
        }
    }

    public static func displayName(for keyCode: UInt16) -> String {
        switch keyCode {
        case a: return "A"
        case s: return "S"
        case d: return "D"
        case f: return "F"
        case h: return "H"
        case g: return "G"
        case z: return "Z"
        case x: return "X"
        case c: return "C"
        case v: return "V"
        case b: return "B"
        case q: return "Q"
        case w: return "W"
        case e: return "E"
        case r: return "R"
        case y: return "Y"
        case t: return "T"
        case one: return "1"
        case two: return "2"
        case three: return "3"
        case four: return "4"
        case five: return "5"
        case six: return "6"
        case seven: return "7"
        case eight: return "8"
        case nine: return "9"
        case zero: return "0"
        case equal: return "="
        case minus: return "-"
        case rightBracket: return "]"
        case leftBracket: return "["
        case o: return "O"
        case u: return "U"
        case i: return "I"
        case p: return "P"
        case returnKey: return "↩"
        case l: return "L"
        case j: return "J"
        case quote: return "'"
        case k: return "K"
        case semicolon: return ";"
        case backslash: return "\\"
        case comma: return ","
        case slash: return "/"
        case n: return "N"
        case m: return "M"
        case period: return "."
        case tab: return "⇥"
        case space: return "Space"
        case grave: return "`"
        case delete: return "⌫"
        case escape: return "⎋"
        case leftCommand: return "Лівий ⌘"
        case rightCommand: return "Правий ⌘"
        case leftShift: return "Лівий ⇧"
        case rightShift: return "Правий ⇧"
        case leftOption: return "Лівий ⌥"
        case rightOption: return "Правий ⌥"
        case leftControl: return "Лівий ⌃"
        case rightControl: return "Правий ⌃"
        case capsLock: return "⇪ Caps Lock"
        case functionKey: return "🌐 Fn"
        case f1: return "F1"
        case f2: return "F2"
        case f3: return "F3"
        case f4: return "F4"
        case f5: return "F5"
        case f6: return "F6"
        case f7: return "F7"
        case f8: return "F8"
        case f9: return "F9"
        case f10: return "F10"
        case f11: return "F11"
        case f12: return "F12"
        case f13: return "F13"
        case f14: return "F14"
        case f15: return "F15"
        case f16: return "F16"
        case f17: return "F17"
        case f18: return "F18"
        case f19: return "F19"
        case f20: return "F20"
        case leftArrow: return "←"
        case rightArrow: return "→"
        case downArrow: return "↓"
        case upArrow: return "↑"
        case forwardDelete: return "⌦"
        default: return "Key(\(keyCode))"
        }
    }
}
