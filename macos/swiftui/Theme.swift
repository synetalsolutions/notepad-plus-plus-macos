import SwiftUI
import AppKit

/// Palette derived from Notepad++'s own dark-mode colours (PowerEditor/src/NppDarkMode.cpp)
/// and the active stylers theme (Active tab focused indicator etc.).
struct AppTheme {
    let isDark: Bool

    // Chrome colours (NppDarkMode default palette)
    let background: Color
    let softerBackground: Color
    let hotBackground: Color
    let text: Color
    let darkerText: Color
    let disabledText: Color
    let edge: Color
    let hotEdge: Color

    // Toolbar / menu / status / title bar
    let chromeBackground: Color
    let statusBackground: Color
    let toolbarBackground: Color

    // Tab bar (TabBar.cpp drawItem logic)
    let tabActiveBg: Color
    let tabInactiveBg: Color
    let tabHoverBg: Color
    let tabActiveText: Color
    let tabInactiveText: Color
    let activeTopBar: Color

    // Editor gutter helpers
    let lineNumberBg: Color
    let lineNumberFg: Color

    init(isDark: Bool, activeTopBarRGB: Int?, lineNumberBgRGB: Int?, lineNumberFgRGB: Int?) {
        self.isDark = isDark
        if isDark {
            // NppDarkMode.cpp lines 215-226
            background = Color(nppRGB: 0x202020)
            softerBackground = Color(nppRGB: 0x383838)
            hotBackground = Color(nppRGB: 0x454545)
            text = Color(nppRGB: 0xE0E0E0)
            darkerText = Color(nppRGB: 0xC0C0C0)
            disabledText = Color(nppRGB: 0x808080)
            edge = Color(nppRGB: 0x646464)
            hotEdge = Color(nppRGB: 0x9B9B9B)

            chromeBackground = Color(nppRGB: 0x202020)
            toolbarBackground = Color(nppRGB: 0x202020)
            statusBackground = Color(nppRGB: 0x202020)

            tabActiveBg = Color(nppRGB: 0x383838)      // getCtrlBackgroundColor()
            tabInactiveBg = Color(nppRGB: 0x202020)    // getBackgroundColor()
            tabHoverBg = Color(nppRGB: 0x2E2E2E)
            tabActiveText = Color(nppRGB: 0xE0E0E0)    // getTextColor()
            tabInactiveText = Color(nppRGB: 0xC0C0C0)  // getDarkerTextColor()
            activeTopBar = Color(nppRGB: activeTopBarRGB ?? 0x80D4B2)
            lineNumberBg = Color(nppRGB: lineNumberBgRGB ?? 0x0C0C0C)
            lineNumberFg = Color(nppRGB: lineNumberFgRGB ?? 0x8A8A8A)
        } else {
            background = Color(nppRGB: 0xF0F0F0)
            softerBackground = Color(nppRGB: 0xE4E4E4)
            hotBackground = Color(nppRGB: 0xD6D6D6)
            text = Color(nppRGB: 0x000000)
            darkerText = Color(nppRGB: 0x404040)
            disabledText = Color(nppRGB: 0x808080)
            edge = Color(nppRGB: 0xA0A0A0)
            hotEdge = Color(nppRGB: 0x707070)

            chromeBackground = Color(nppRGB: 0xF0F0F0)
            toolbarBackground = Color(nppRGB: 0xF0F0F0)
            statusBackground = Color(nppRGB: 0xF0F0F0)

            tabActiveBg = Color(nppRGB: 0xF5F5F5)
            tabInactiveBg = Color(nppRGB: 0xDADADA)
            tabHoverBg = Color(nppRGB: 0xE6E6E6)
            tabActiveText = Color(nppRGB: 0x000000)
            tabInactiveText = Color(nppRGB: 0x303030)
            activeTopBar = Color(nppRGB: activeTopBarRGB ?? 0xFAAA3C)
            lineNumberBg = Color(nppRGB: lineNumberBgRGB ?? 0xE4E4E4)
            lineNumberFg = Color(nppRGB: lineNumberFgRGB ?? 0x808080)
        }
    }

    static func from(model: AppModel) -> AppTheme {
        let cfg = model.cfg
        let styles = cfg.effectiveGlobalStyles()
        let def = styles["Default Style"]
        var dark = cfg.themeName.lowercased().contains("dark")
        if let def = def, def.hasBg {
            let r = (def.bgRGB >> 16) & 0xFF
            let g = (def.bgRGB >> 8) & 0xFF
            let b = def.bgRGB & 0xFF
            let lum = 0.2126 * Double(r) + 0.7152 * Double(g) + 0.0722 * Double(b)
            dark = lum < 128
        }
        let topStyle = styles["Active tab focused indicator"]
        let lnStyle = styles["Line number margin"]
        return AppTheme(
            isDark: dark,
            activeTopBarRGB: topStyle?.hasFg == true ? Int(topStyle!.fgRGB) : nil,
            lineNumberBgRGB: lnStyle?.hasBg == true ? Int(lnStyle!.bgRGB) : nil,
            lineNumberFgRGB: lnStyle?.hasFg == true ? Int(lnStyle!.fgRGB) : nil
        )
    }
}

extension Color {
    init(nppRGB rgb: Int, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((rgb >> 16) & 0xFF) / 255.0,
            green: Double((rgb >> 8) & 0xFF) / 255.0,
            blue: Double(rgb & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}
