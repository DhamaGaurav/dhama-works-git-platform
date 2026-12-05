import SwiftUI
import UIKit

// Colours from the Expo app's theme/tokens.ts. Light and dark values are set by hand.
extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xff) / 255,
            green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255,
            alpha: 1
        )
    }
}

private func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
    Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
    })
}

enum Pal {
    static let ground = dyn(0xFBF5EC, 0x17120F)
    static let ink = dyn(0x231E1A, 0xF3EADF)
    static let muted = dyn(0x6E6358, 0xA89B8C)
    static let faint = dyn(0x9A8F82, 0x7D7065)
    static let card = dyn(0xFFFFFF, 0x221C18)
    static let accent = dyn(0x5B4FD6, 0x6F63E6)
    static let accentInk = Color.white
    static let warn = dyn(0x975B0D, 0xE8A94A)
    static let crit = dyn(0xB83729, 0xF0806F)
    static let pubInk = dyn(0x1B7489, 0x7CC9DC)
    static let pubBg = dyn(0xE3F1F5, 0x15333B)
    static let privInk = dyn(0x5B4FD6, 0xB7B1FF)
    static let privBg = dyn(0xECEAFB, 0x2A2750)
    static let shadow = dyn(0x231E1A, 0x000000)
}

// Branch colours. Index 0 is the default branch. A colour belongs to a branch, never to a status.
private let laneLightHex: [UInt32] = [0x2F6FD9, 0xB3389F, 0xE0532F, 0x219AB0, 0xC38611, 0x2F8F5B, 0x3C6FD1, 0x8E5B2E, 0x7F9A1E, 0xC2416B]
private let laneDarkHex: [UInt32] = [0x78A9F4, 0xDB78C9, 0xF08A58, 0x52D9C8, 0xE0C85A, 0x6BCB94, 0x7FA6F0, 0xC99467, 0xB6CC5A, 0xEE7FA0]

func laneColor(_ lane: Int) -> Color {
    dyn(laneLightHex[lane % laneLightHex.count], laneDarkHex[lane % laneDarkHex.count])
}

// The same colour as a plain value, for drawing inside a Canvas.
func laneUIColor(_ lane: Int, dark: Bool) -> Color {
    let hex = dark ? laneDarkHex : laneLightHex
    return Color(uiColor: UIColor(hex: hex[lane % hex.count]))
}
