import SwiftUI
import UIKit

// Design tokens from the Mobile Design Direction canvas. Every colour has a light and a dark value
// and follows the system setting (or the Settings override, see AppAppearance).
extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xff) / 255,
            green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255,
            alpha: alpha
        )
    }
}

func dyn(_ light: UInt32, _ dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
    Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(hex: dark, alpha: darkAlpha)
            : UIColor(hex: light, alpha: lightAlpha)
    })
}

enum Pal {
    static let ground = dyn(0xFBF5EC, 0x17120F)
    static let ink = dyn(0x231E1A, 0xF3EADF)
    static let muted = dyn(0x6E6358, 0xA89B8C)
    static let faint = dyn(0x9A8F82, 0x7D7065)
    static let card = dyn(0xFFFFFF, 0x221C18)
    static let line = dyn(0xEFE6D8, 0x3A3029)
    static let windowLine = dyn(0xE0D3BF, 0x3A3029)
    static let seg = dyn(0xF1E9DB, 0x2A221D)
    static let accent = dyn(0x5B4FD6, 0x6F63E6)
    static let accentInk = Color.white
    static let good = dyn(0x287954, 0x5BC18F)
    static let goodBg = dyn(0xE6F2EC, 0x17302A)
    static let recent = dyn(0x1B7489, 0x5CC0D8)
    static let warn = dyn(0x975B0D, 0xE8A94A)
    static let warnBg = dyn(0xFBF1E0, 0x3D2E12)
    static let crit = dyn(0xB83729, 0xF0806F)
    static let pubInk = dyn(0x1B7489, 0x7CC9DC)
    static let pubBg = dyn(0xE3F1F5, 0x15333B)
    static let privInk = dyn(0x5B4FD6, 0xB7B1FF)
    static let privBg = dyn(0xECEAFB, 0x2A2750)
    static let shadow = dyn(0x231E1A, 0x000000, lightAlpha: 0.3, darkAlpha: 0.5)
    static let haze = dyn(0xFBF5EC, 0x17120F, lightAlpha: 0.7, darkAlpha: 0.7)
    static let blue = dyn(0x2F6FD9, 0x78A9F4)
}

// Branch colours. Lane 0 is the default branch; other branches hash to one of nine colours.
// Same as the web app's --lane0 ... --lane9.
private let branchLightHex: [UInt32] = [0x2F6FD9, 0xB3389F, 0xE0532F, 0x219AB0, 0xC38611, 0x4B6584, 0x7B1FA2, 0x8E5B2E, 0x7F9A1E, 0xC2416B]
private let branchDarkHex: [UInt32] = [0x78A9F4, 0xDB78C9, 0xF08A58, 0x52D9C8, 0xE0C85A, 0xC5B4E3, 0xA56BE0, 0xC99467, 0xB6CC5A, 0xEE7FA0]

func branchColor(_ index: Int) -> Color {
    dyn(branchLightHex[index % branchLightHex.count], branchDarkHex[index % branchDarkHex.count])
}

func branchUIColor(_ index: Int, dark: Bool) -> Color {
    let hex = dark ? branchDarkHex : branchLightHex
    return Color(uiColor: UIColor(hex: hex[index % hex.count]))
}

// Font helper. Manrope and JetBrains Mono are not bundled yet, so this falls back to the system faces
// with the same weights. When the font files are added, only these two functions change.
enum Type {
    static func text(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

// Corner radii and spacing from the canvas.
enum Metrics {
    static let margin: CGFloat = 24
    static let cardRadius: CGFloat = 18
    static let rowRadius: CGFloat = 14
    static let footerHeight: CGFloat = 66
    static let footerInset: CGFloat = 20
    static let footerLift: CGFloat = 28
}
