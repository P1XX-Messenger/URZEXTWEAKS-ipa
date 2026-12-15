import SwiftUI

// MARK: - Flag theme (v7.0)

struct WTTheme {
    let language: WTLanguage
    let accent: Color
    let accentDeep: Color
    let secondary: Color
    let gradientColors: [Color]
    let gradientStart: UnitPoint
    let gradientEnd: UnitPoint

    static func forLanguage(_ language: WTLanguage) -> WTTheme {
        switch language {
        case .enUS:
            return WTTheme(
                language: .enUS,
                accent: Color(red: 0x0A / 255, green: 0x84 / 255, blue: 0xFF / 255),
                accentDeep: Color(red: 0x0A / 255, green: 0x2A / 255, blue: 0x6B / 255),
                secondary: Color(red: 0xB2 / 255, green: 0x22 / 255, blue: 0x34 / 255),
                gradientColors: [
                    Color(red: 0x0A / 255, green: 0x84 / 255, blue: 0xFF / 255),
                    Color(red: 0x0A / 255, green: 0x2A / 255, blue: 0x6B / 255),
                ],
                gradientStart: .topLeading,
                gradientEnd: .bottomTrailing
            )
        case .id:
            return WTTheme(
                language: .id,
                accent: Color(red: 0xE7 / 255, green: 0x00 / 255, blue: 0x0B / 255),
                accentDeep: Color(red: 0xA8 / 255, green: 0x00 / 255, blue: 0x08 / 255),
                secondary: .white,
                gradientColors: [
                    Color(red: 0xE7 / 255, green: 0x00 / 255, blue: 0x0B / 255),
                    Color(red: 0xA8 / 255, green: 0x00 / 255, blue: 0x08 / 255),
                ],
                gradientStart: .top,
                gradientEnd: .bottom
            )
        case .zhHans:
            return WTTheme(
                language: .zhHans,
                accent: Color(red: 0xDE / 255, green: 0x29 / 255, blue: 0x10 / 255),
                accentDeep: Color(red: 0x7A / 255, green: 0x13 / 255, blue: 0x0A / 255),
                secondary: Color(red: 0xFF / 255, green: 0xDE / 255, blue: 0x00 / 255),
                gradientColors: [
                    Color(red: 0xDE / 255, green: 0x29 / 255, blue: 0x10 / 255),
                    Color(red: 0x7A / 255, green: 0x13 / 255, blue: 0x0A / 255),
                ],
                gradientStart: .topLeading,
                gradientEnd: .bottomTrailing
            )
        case .vi:
            return WTTheme(
                language: .vi,
                accent: Color(red: 0xDA / 255, green: 0x25 / 255, blue: 0x1D / 255),
                accentDeep: Color(red: 0xFF / 255, green: 0x5A / 255, blue: 0x2A / 255),
                secondary: Color(red: 1, green: 1, blue: 0),
                gradientColors: [
                    Color(red: 0xDA / 255, green: 0x25 / 255, blue: 0x1D / 255),
                    Color(red: 0xFF / 255, green: 0x5A / 255, blue: 0x2A / 255),
                ],
                gradientStart: .leading,
                gradientEnd: .trailing
            )
        case .ru:
            return WTTheme(
                language: .ru,
                accent: Color(red: 0x00 / 255, green: 0x39 / 255, blue: 0xA6 / 255),
                accentDeep: Color(red: 0x00 / 255, green: 0x22 / 255, blue: 0x6E / 255),
                secondary: Color(red: 0xD5 / 255, green: 0x2B / 255, blue: 0x1E / 255),
                gradientColors: [
                    Color(red: 0x00 / 255, green: 0x39 / 255, blue: 0xA6 / 255),
                    Color(red: 0x00 / 255, green: 0x22 / 255, blue: 0x6E / 255),
                ],
                gradientStart: .top,
                gradientEnd: .bottom
            )
        case .ar:
            return WTTheme(
                language: .ar,
                accent: Color(red: 0x00 / 255, green: 0x6C / 255, blue: 0x35 / 255),
                accentDeep: Color(red: 0x00 / 255, green: 0x4D / 255, blue: 0x26 / 255),
                secondary: .white,
                gradientColors: [
                    Color(red: 0x00 / 255, green: 0x6C / 255, blue: 0x35 / 255),
                    Color(red: 0x00 / 255, green: 0x4D / 255, blue: 0x26 / 255),
                ],
                gradientStart: .top,
                gradientEnd: .bottom
            )
        case .ptBR:
            return WTTheme(
                language: .ptBR,
                accent: Color(red: 0x00 / 255, green: 0x9C / 255, blue: 0x3B / 255),
                accentDeep: Color(red: 0x00 / 255, green: 0x6B / 255, blue: 0x28 / 255),
                secondary: Color(red: 0xFF / 255, green: 0xDF / 255, blue: 0x00 / 255),
                gradientColors: [
                    Color(red: 0x00 / 255, green: 0x9C / 255, blue: 0x3B / 255),
                    Color(red: 0xFF / 255, green: 0xDF / 255, blue: 0x00 / 255),
                ],
                gradientStart: .topLeading,
                gradientEnd: .bottomTrailing
            )
        case .es:
            return WTTheme(
                language: .es,
                accent: Color(red: 0xAA / 255, green: 0x15 / 255, blue: 0x1B / 255),
                accentDeep: Color(red: 0x7A / 255, green: 0x0E / 255, blue: 0x13 / 255),
                secondary: Color(red: 0xF1 / 255, green: 0xBF / 255, blue: 0x00 / 255),
                gradientColors: [
                    Color(red: 0xAA / 255, green: 0x15 / 255, blue: 0x1B / 255),
                    Color(red: 0x7A / 255, green: 0x0E / 255, blue: 0x13 / 255),
                ],
                gradientStart: .top,
                gradientEnd: .bottom
            )
        case .fr:
            return WTTheme(
                language: .fr,
                accent: Color(red: 0x00 / 255, green: 0x55 / 255, blue: 0xA4 / 255),
                accentDeep: Color(red: 0x00 / 255, green: 0x3D / 255, blue: 0x75 / 255),
                secondary: Color(red: 0xEF / 255, green: 0x41 / 255, blue: 0x35 / 255),
                gradientColors: [
                    Color(red: 0x00 / 255, green: 0x55 / 255, blue: 0xA4 / 255),
                    Color(red: 0xEF / 255, green: 0x41 / 255, blue: 0x35 / 255),
                ],
                gradientStart: .topLeading,
                gradientEnd: .bottomTrailing
            )
        case .eu:
            return WTTheme(
                language: .eu,
                accent: Color(red: 0xC6 / 255, green: 0x0B / 255, blue: 0x1E / 255),
                accentDeep: Color(red: 0x7E / 255, green: 0x0A / 255, blue: 0x13 / 255),
                secondary: Color(red: 0x00 / 255, green: 0x9B / 255, blue: 0x48 / 255),
                gradientColors: [
                    Color(red: 0xC6 / 255, green: 0x0B / 255, blue: 0x1E / 255),
                    Color(red: 0x7E / 255, green: 0x0A / 255, blue: 0x13 / 255),
                ],
                gradientStart: .topLeading,
                gradientEnd: .bottomTrailing
            )
        case .ms:
            return WTTheme(
                language: .ms,
                accent: Color(red: 0x01 / 255, green: 0x00 / 255, blue: 0x66 / 255),
                accentDeep: Color(red: 0x00 / 255, green: 0x00 / 255, blue: 0x33 / 255),
                secondary: Color(red: 0xFF / 255, green: 0xCC / 255, blue: 0x00 / 255),
                gradientColors: [
                    Color(red: 0x01 / 255, green: 0x00 / 255, blue: 0x66 / 255),
                    Color(red: 0x00 / 255, green: 0x00 / 255, blue: 0x33 / 255),
                ],
                gradientStart: .top,
                gradientEnd: .bottom
            )
        case .msBN:
            return WTTheme(
                language: .msBN,
                accent: Color(red: 0xF7 / 255, green: 0xE0 / 255, blue: 0x17 / 255),
                accentDeep: Color(red: 0xC9 / 255, green: 0xB4 / 255, blue: 0x00 / 255),
                secondary: Color(red: 0xCE / 255, green: 0x11 / 255, blue: 0x26 / 255),
                gradientColors: [
                    Color(red: 0xF7 / 255, green: 0xE0 / 255, blue: 0x17 / 255),
                    Color(red: 0xC9 / 255, green: 0xB4 / 255, blue: 0x00 / 255),
                ],
                gradientStart: .leading,
                gradientEnd: .trailing
            )
        case .enSG:
            return WTTheme(
                language: .enSG,
                accent: Color(red: 0xEF / 255, green: 0x33 / 255, blue: 0x40 / 255),
                accentDeep: Color(red: 0xB3 / 255, green: 0x12 / 255, blue: 0x1F / 255),
                secondary: .white,
                gradientColors: [
                    Color(red: 0xEF / 255, green: 0x33 / 255, blue: 0x40 / 255),
                    Color(red: 0xB3 / 255, green: 0x12 / 255, blue: 0x1F / 255),
                ],
                gradientStart: .topLeading,
                gradientEnd: .bottomTrailing
            )
        case .fa:
            return WTTheme(
                language: .fa,
                accent: Color(red: 0x23 / 255, green: 0x9F / 255, blue: 0x40 / 255),
                accentDeep: Color(red: 0x14 / 255, green: 0x5C / 255, blue: 0x26 / 255),
                secondary: Color(red: 0xDA / 255, green: 0x00 / 255, blue: 0x01 / 255),
                gradientColors: [
                    Color(red: 0x23 / 255, green: 0x9F / 255, blue: 0x40 / 255),
                    Color(red: 0x14 / 255, green: 0x5C / 255, blue: 0x26 / 255),
                ],
                gradientStart: .top,
                gradientEnd: .bottom
            )
        case .ro:
            return WTTheme(
                language: .ro,
                accent: Color(red: 0x00 / 255, green: 0x2B / 255, blue: 0x7F / 255),
                accentDeep: Color(red: 0x00 / 255, green: 0x18 / 255, blue: 0x45 / 255),
                secondary: Color(red: 0xFC / 255, green: 0xD1 / 255, blue: 0x16 / 255),
                gradientColors: [
                    Color(red: 0x00 / 255, green: 0x2B / 255, blue: 0x7F / 255),
                    Color(red: 0xFC / 255, green: 0xD1 / 255, blue: 0x16 / 255),
                    Color(red: 0xCE / 255, green: 0x11 / 255, blue: 0x26 / 255),
                ],
                gradientStart: .leading,
                gradientEnd: .trailing
            )
        case .ur:
            return WTTheme(
                language: .ur,
                accent: Color(red: 0x01 / 255, green: 0x41 / 255, blue: 0x1C / 255),
                accentDeep: Color(red: 0x00 / 255, green: 0x22 / 255, blue: 0x0F / 255),
                secondary: .white,
                gradientColors: [
                    Color(red: 0x01 / 255, green: 0x41 / 255, blue: 0x1C / 255),
                    Color(red: 0x00 / 255, green: 0x22 / 255, blue: 0x0F / 255),
                ],
                gradientStart: .topLeading,
                gradientEnd: .bottomTrailing
            )
        case .zhHK:
            return WTTheme(
                language: .zhHK,
                accent: Color(red: 0xDE / 255, green: 0x29 / 255, blue: 0x10 / 255),
                accentDeep: Color(red: 0x7A / 255, green: 0x13 / 255, blue: 0x0A / 255),
                secondary: .white,
                gradientColors: [
                    Color(red: 0xDE / 255, green: 0x29 / 255, blue: 0x10 / 255),
                    Color(red: 0x7A / 255, green: 0x13 / 255, blue: 0x0A / 255),
                ],
                gradientStart: .top,
                gradientEnd: .bottom
            )
        case .enPG:
            return WTTheme(
                language: .enPG,
                accent: Color(red: 0xCE / 255, green: 0x11 / 255, blue: 0x26 / 255),
                accentDeep: Color(red: 0x7A / 255, green: 0x0D / 255, blue: 0x16 / 255),
                secondary: .black,
                gradientColors: [
                    Color(red: 0xCE / 255, green: 0x11 / 255, blue: 0x26 / 255),
                    Color(red: 0x7A / 255, green: 0x0D / 255, blue: 0x16 / 255),
                ],
                gradientStart: .topLeading,
                gradientEnd: .bottomTrailing
            )
        case .enNG:
            return WTTheme(
                language: .enNG,
                accent: Color(red: 0x00 / 255, green: 0x87 / 255, blue: 0x51 / 255),
                accentDeep: Color(red: 0x00 / 255, green: 0x4D / 255, blue: 0x2D / 255),
                secondary: .white,
                gradientColors: [
                    Color(red: 0x00 / 255, green: 0x87 / 255, blue: 0x51 / 255),
                    .white,
                    Color(red: 0x00 / 255, green: 0x87 / 255, blue: 0x51 / 255),
                ],
                gradientStart: .leading,
                gradientEnd: .trailing
            )
        case .koKP:
            return WTTheme(
                language: .koKP,
                accent: Color(red: 0xED / 255, green: 0x1C / 255, blue: 0x27 / 255),
                accentDeep: Color(red: 0x9E / 255, green: 0x0F / 255, blue: 0x18 / 255),
                secondary: Color(red: 0x02 / 255, green: 0x4F / 255, blue: 0xA2 / 255),
                gradientColors: [
                    Color(red: 0xED / 255, green: 0x1C / 255, blue: 0x27 / 255),
                    Color(red: 0x02 / 255, green: 0x4F / 255, blue: 0xA2 / 255),
                ],
                gradientStart: .top,
                gradientEnd: .bottom
            )
        case .system:
            return WTTheme.forLanguage(WTSystemLanguage.resolve())
        }
    }

    var gradient: LinearGradient {
        LinearGradient(colors: gradientColors, startPoint: gradientStart, endPoint: gradientEnd)
    }
}
