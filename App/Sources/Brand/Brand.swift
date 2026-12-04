import SwiftUI

/// Single source of truth for branding: name, palette, fonts, product IDs.
/// Build-level values (display name, bundle IDs) live in Config/Brand.xcconfig; all UI copy lives in Copy.swift.
enum Brand {
    static var name: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Mossvale" }
    static var appGroup: String { Bundle.main.object(forInfoDictionaryKey: "MVAppGroup") as? String ?? "group.com.mossvale.app" }
    static var iCloudContainer: String { Bundle.main.object(forInfoDictionaryKey: "MVICloudContainer") as? String ?? "iCloud.com.mossvale.app" }
    static var bundleID: String { Bundle.main.bundleIdentifier ?? "com.mossvale.app" }
    /// The App Store page (set MV_APP_STORE_ID in Config/Brand.xcconfig once the app has one); else the App Store app.
    static var appStoreURL: URL {
        if let id = Bundle.main.object(forInfoDictionaryKey: "MVAppStoreID") as? String, !id.isEmpty,
           let url = URL(string: "itms-apps://apps.apple.com/app/id\(id)") { return url }
        return URL(string: "itms-apps://apps.apple.com")!
    }

    enum Product {
        static var pro: String { "\(Brand.bundleID).pro" }
        static var cosmeticAutumn: String { "\(Brand.bundleID).cosmetic.autumn" }
        static var cosmeticMeadow: String { "\(Brand.bundleID).cosmetic.meadow" }
        static var tips: [String] { ["small", "medium", "large"].map { "\(Brand.bundleID).tip.\($0)" } }
        static var all: [String] { [pro, cosmeticAutumn, cosmeticMeadow] + tips }
        /// A gem pack's App Store id from its gems.json `product` ("gems.80" → "<bundle>.gems.80").
        static func gems(_ suffix: String) -> String { "\(Brand.bundleID).\(suffix)" }
        /// The gems.json `product` of an App Store id, when it is a gem pack.
        static func gemSuffix(_ productID: String) -> String? {
            let prefix = "\(Brand.bundleID).gems."
            return productID.hasPrefix(prefix) ? String(productID.dropFirst(Brand.bundleID.count + 1)) : nil
        }
        /// Placeholder shown before StoreKit answers.
        static let proFallbackPrice = "$6.99"
    }

    enum Palette {
        // Board & chrome
        static let backdrop = Color(hex: 0x1D3C3A)        // deep teal-green behind the board
        static let backdropDeep = Color(hex: 0x132A29)
        static let wood = Color(hex: 0x5A3E2B)
        static let woodDark = Color(hex: 0x37251A)
        static let woodLight = Color(hex: 0x7E5A3C)
        static let gold = Color(hex: 0xC9A04A)
        static let goldLight = Color(hex: 0xEACB7C)
        static let creamText = Color(hex: 0xF5EAD2)        // text on wood / teal
        // Parchment surfaces (cards, sheets)
        static let paper = Color(hex: 0xE9D9B6)
        static let paperDeep = Color(hex: 0xD9C397)
        static let card = Color(hex: 0xF4E8CC)
        static let line = Color(hex: 0xB8975F)
        /// Sheets: a light, warm page so dark ink reads at a glance (never the dark board under a sheet).
        static let sheet = Color(hex: 0xFBF4E4)
        static let sheetDeep = Color(hex: 0xF1E3C4)
        static let ink = Color(hex: 0x352619)
        static let inkSoft = Color(hex: 0x6E5840)
        // Accents
        static let moss = Color(hex: 0x2F6E52)             // primary action green
        static let mossDeep = Color(hex: 0x214F3B)
        static let sage = Color(hex: 0x8FAF8A)
        static let honey = Color(hex: 0xC9A04A)
        /// Deep amber for upgrade buttons: honey hue with enough contrast for cream text.
        static let amber = Color(hex: 0x9A6A22)
        static let wheat = Color(hex: 0xEACB7C)
        static let creek = Color(hex: 0x3F86A8)
        static let terracotta = Color(hex: 0xB0523A)
        /// The hard currency: a clear emerald that reads on wood, paper and teal.
        static let gem = Color(hex: 0x2BB39A)
        static let gemDeep = Color(hex: 0x16786A)

        /// Equipment rarity: common, uncommon, rare, epic, legendary.
        static func rarity(_ i: Int) -> Color {
            [Color(hex: 0x8C8577), Color(hex: 0x4E9A4A), Color(hex: 0x3F7FC4), Color(hex: 0x8E4FC2), Color(hex: 0xD98C1F)][max(0, min(4, i))]
        }

        static func skill(_ id: String) -> Color {
            switch id {
            case "farming": return Color(hex: 0x4F8A3C)
            case "fishing": return creek
            case "foraging": return Color(hex: 0x7C8F3A)
            case "woodcutting": return Color(hex: 0x8B5E34)
            case "mining": return Color(hex: 0x6F7A84)
            case "cooking": return terracotta
            case "crafting": return Color(hex: 0xA47A3A)
            case "husbandry": return Color(hex: 0xC08A2E)
            default: return sage
            }
        }
    }

    enum Typeface {
        static func display(_ style: Font.TextStyle = .largeTitle) -> Font { .system(style, design: .serif).weight(.bold) }
        static func title(_ style: Font.TextStyle = .title3) -> Font { .system(style, design: .serif).weight(.bold) }
        static func body(_ style: Font.TextStyle = .body) -> Font { .system(style, design: .default) }
        static func number(_ style: Font.TextStyle = .body) -> Font { .system(style, design: .rounded).weight(.semibold).monospacedDigit() }
    }

    enum Metrics {
        static let corner: CGFloat = 14
        static let padding: CGFloat = 16
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}
