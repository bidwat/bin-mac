import SwiftUI

// Design system matching the Bin HTML prototype.
// Fonts (Cormorant Garamond, DM Sans, IBM Plex Mono) fall back to system fonts
// until you download them from Google Fonts and add them to the Xcode target.
enum DS {
    static let ink       = Color(hex: "0C0B09")
    static let muted     = Color(hex: "8C8A84")
    static let rule      = Color(hex: "E2DFD8")
    static let bg        = Color(hex: "F6F4EF")
    static let accent    = Color(hex: "C8102E")
    static let digestBg  = Color(hex: "EDE8DC")
    static let digestRule = Color(hex: "D8D3C8")
    static let cream     = Color(hex: "F0EDE5")
    static let ruleHex   = Color(hex: "EDEAE2")

    static func typeColor(_ type: ItemType) -> Color {
        switch type {
        case .idea:      return Color(hex: "C8102E")
        case .task:      return Color(hex: "0C0B09")
        case .person:    return Color(hex: "2C4A8C")
        case .reminder:  return Color(hex: "B86A00")
        case .event:     return Color(hex: "1A5C38")
        case .reference: return Color(hex: "5C1F6E")
        case .note:      return Color(hex: "6B6960")
        }
    }

    static func actionColor(_ act: Actionability) -> Color {
        switch act {
        case .now:        return Color(hex: "C8102E")
        case .soon:       return Color(hex: "B86A00")
        case .eventually: return Color(hex: "E2DFD8")
        case .never:      return .clear
        }
    }

    static func mono(_ size: CGFloat) -> Font {
        .custom("IBM Plex Mono", size: size)
    }
    static func sans(_ size: CGFloat) -> Font {
        .custom("DM Sans", size: size)
    }
    static func serif(_ size: CGFloat, italic: Bool = false) -> Font {
        let name = italic ? "Cormorant Garamond Italic" : "Cormorant Garamond"
        return .custom(name, size: size)
    }
}

extension Color {
    init(hex: String) {
        var h = hex.trimmingCharacters(in: .alphanumerics.inverted)
        if h.count == 3 { h = h.flatMap { ["\($0)", "\($0)"] }.joined() }
        var n: UInt64 = 0
        Scanner(string: h).scanHexInt64(&n)
        self.init(
            red:   Double((n >> 16) & 0xFF) / 255,
            green: Double((n >> 8)  & 0xFF) / 255,
            blue:  Double(n & 0xFF)         / 255
        )
    }
}
