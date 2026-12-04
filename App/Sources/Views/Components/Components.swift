import SwiftUI
import MossvaleEngine

// MARK: - Surface context

private struct OnDarkKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// True when content sits directly on the teal board backdrop (text switches to cream).
    var onDark: Bool {
        get { self[OnDarkKey.self] }
        set { self[OnDarkKey.self] = newValue }
    }
}

extension Color {
    static func text(_ onDark: Bool) -> Color { onDark ? Brand.Palette.creamText : Brand.Palette.ink }
    static func textSoft(_ onDark: Bool) -> Color { onDark ? Brand.Palette.creamText.opacity(0.72) : Brand.Palette.inkSoft }
}

// MARK: - Art

/// Loads a swappable art asset by its scheme name (building_mill, zone_quarry, item_trout, villager_tomas, ui_coin…).
/// Anything not produced yet falls back to a placeholder, so new art drops in with no code change.
struct ArtImage: View {
    let name: String
    var fallback: Fallback = .auto
    var contentMode: ContentMode = .fit

    enum Fallback { case auto, symbol(String, Color), tile }

    var body: some View {
        if let ui = UIImage(named: name) {
            Image(uiImage: ui).resizable().aspectRatio(contentMode: contentMode)
        } else {
            switch resolved {
            case .symbol(let s, let c):
                ZStack {
                    Circle().fill(c.opacity(0.2))
                    Circle().strokeBorder(c.opacity(0.4), lineWidth: 1)
                    GeometryReader { g in
                        Image(systemName: s).resizable().scaledToFit().foregroundStyle(c.opacity(0.9)).padding(g.size.width * 0.24)
                    }
                }
            case .tile, .auto:
                if let t = UIImage(named: "tile_meadow") {
                    Image(uiImage: t).resizable().aspectRatio(contentMode: .fit).opacity(0.6)
                } else {
                    RoundedRectangle(cornerRadius: 12).fill(Brand.Palette.backdrop)
                }
            }
        }
    }

    private var resolved: Fallback {
        if case .auto = fallback {
            if name.hasPrefix("villager_") { return .symbol("person.crop.circle.fill", Brand.Palette.terracotta) }
            if name.hasPrefix("char_") { return .symbol("figure.walk", Brand.Palette.moss) }
            if name.hasPrefix("pet_") { return .symbol("pawprint.fill", Brand.Palette.honey) }
            if name.hasPrefix("item_") || name.hasPrefix("ui_") || name.hasPrefix("skill_") { return .symbol("sparkle", Brand.Palette.gold) }
            return .tile
        }
        return fallback
    }
}

/// Painted UI icon (ui_*, skill_*) with an SF Symbol fallback.
struct GameIcon: View {
    let name: String
    let fallback: String
    var size: CGFloat = 28
    var tint: Color = Brand.Palette.gold
    var body: some View {
        Group {
            if let ui = UIImage(named: name) {
                Image(uiImage: ui).resizable().scaledToFit()
            } else {
                Image(systemName: fallback).resizable().scaledToFit().foregroundStyle(tint).padding(size * 0.1)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Small painted icon for an item, with category-based fallbacks.
struct ItemIcon: View {
    let item: ItemDef?
    var size: CGFloat = 36
    var silhouette = false

    var body: some View {
        Group {
            if let item, UIImage(named: item.art) != nil {
                Image(item.art).resizable().scaledToFit()
            } else {
                ArtImage(name: item?.art ?? "", fallback: .symbol(symbol, color))
            }
        }
        .frame(width: size, height: size)
        .colorMultiply(silhouette ? Color(hex: 0x3A2E22) : .white)
        .opacity(silhouette ? 0.55 : 1)
        .accessibilityHidden(true)
    }

    private var symbol: String {
        switch item?.category {
        case .crop: return "carrot.fill"
        case .fish: return "fish.fill"
        case .forage: return "leaf.fill"
        case .log: return "tree.fill"
        case .ore: return "mountain.2.fill"
        case .animal: return "oval.portrait.fill"
        case .rare: return "sparkles"
        case .dish: return "fork.knife"
        case .material: return "shippingbox.fill"
        case .tool: return "hammer.fill"
        case nil: return "questionmark"
        }
    }
    private var color: Color {
        switch item?.category {
        case .fish: return Brand.Palette.creek
        case .rare: return Brand.Palette.gold
        case .dish: return Brand.Palette.terracotta
        case .ore, .tool: return Color(hex: 0x6F7A84)
        default: return Brand.Palette.moss
        }
    }
}

// MARK: - Surfaces

/// Parchment panel with a wood-and-gold double border: the main card of the game UI.
struct PaperCard<Content: View>: View {
    var padding: CGFloat = Brand.Metrics.padding
    @ViewBuilder var content: Content
    var body: some View {
        content
            .environment(\.onDark, false)
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous)
                    .fill(LinearGradient(colors: [Brand.Palette.card, Brand.Palette.paper], startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black.opacity(0.35), radius: 6, y: 3)
            )
            .overlay(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous).strokeBorder(Brand.Palette.woodLight, lineWidth: 2))
            .overlay(RoundedRectangle(cornerRadius: Brand.Metrics.corner - 3, style: .continuous).strokeBorder(Brand.Palette.goldLight.opacity(0.55), lineWidth: 1).padding(3))
    }
}

/// Parchment background for sheets.
struct PaperBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Brand.Palette.card, Brand.Palette.paper], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [.clear, Brand.Palette.paperDeep.opacity(0.6)], center: .center, startRadius: 200, endRadius: 700)
        }
        .ignoresSafeArea()
    }
}

/// Deep teal backdrop for the main tabs, like a game table.
struct BoardBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Brand.Palette.backdrop, Brand.Palette.backdropDeep], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Color(hex: 0x2B5653).opacity(0.7), .clear], center: .init(x: 0.5, y: 0.3), startRadius: 10, endRadius: 420)
        }
        .ignoresSafeArea()
    }
}

/// Wooden bar used for the top resource bar and the tab bar.
struct WoodBar<Content: View>: View {
    var corner: CGFloat = 16
    @ViewBuilder var content: Content
    var body: some View {
        content
            .environment(\.onDark, true)
            .background(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(LinearGradient(colors: [Brand.Palette.woodLight, Brand.Palette.wood, Brand.Palette.woodDark], startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black.opacity(0.45), radius: 6, y: 3)
            )
            .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(Brand.Palette.gold.opacity(0.75), lineWidth: 1.5))
    }
}

struct SectionTitle: View {
    @Environment(\.onDark) private var onDark
    let text: String
    var trailing: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text).font(Brand.Typeface.title(.headline)).foregroundStyle(Color.text(onDark))
            Spacer()
            if let trailing { Text(trailing).font(.footnote.weight(.semibold)).foregroundStyle(Color.textSoft(onDark)) }
        }
        .accessibilityAddTraits(.isHeader)
    }
}

/// Chunky game button: glossy gradient, gold rim, cream label.
struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = Brand.Palette.moss
    func makeBody(configuration: Configuration) -> some View { PrimaryButtonBody(configuration: configuration, color: color) }
}
private struct PrimaryButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let color: Color
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        let c = enabled ? color : Color(hex: 0x8C7B62)
        configuration.label
            .font(.headline.weight(.bold))
            .foregroundStyle(Brand.Palette.creamText)
            .shadow(color: .black.opacity(0.35), radius: 0, y: 1)
            .padding(.vertical, 14).padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [c.opacity(0.8), c, c.opacity(0.7)], startPoint: .top, endPoint: .bottom))
            )
            .overlay(alignment: .top) {
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.white.opacity(0.16)).frame(height: 16).padding(.horizontal, 6).padding(.top, 4)
            }
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Brand.Palette.goldLight.opacity(enabled ? 0.9 : 0.4), lineWidth: 2))
            .shine(RoundedRectangle(cornerRadius: 14, style: .continuous), active: enabled)
            // Pressed: the button sinks into its shadow; released: it springs back up with a small overshoot.
            .shadow(color: .black.opacity(configuration.isPressed ? 0.15 : 0.3), radius: configuration.isPressed ? 1 : 3, y: configuration.isPressed ? 0 : 3)
            .scaleEffect(x: configuration.isPressed ? 0.98 : 1, y: configuration.isPressed ? 0.94 : 1)
            .offset(y: configuration.isPressed ? 2 : 0)
            .animation(configuration.isPressed ? .easeOut(duration: 0.07) : .spring(response: 0.3, dampingFraction: 0.45), value: configuration.isPressed)
    }
}

/// Small secondary button.
struct SoftButtonStyle: ButtonStyle {
    var color: Color = Brand.Palette.moss
    func makeBody(configuration: Configuration) -> some View { SoftButtonBody(configuration: configuration, color: color) }
}
private struct SoftButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let color: Color
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        configuration.label
            .font(.subheadline.weight(.bold))
            .foregroundStyle(enabled ? Brand.Palette.creamText : Brand.Palette.inkSoft.opacity(0.7))
            .padding(.vertical, 8).padding(.horizontal, 14)
            .background(Capsule().fill(enabled ? AnyShapeStyle(LinearGradient(colors: [color.opacity(0.85), color], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Brand.Palette.paperDeep)))
            .overlay(Capsule().strokeBorder(enabled ? Brand.Palette.goldLight.opacity(0.8) : Brand.Palette.line.opacity(0.6), lineWidth: 1.5))
            .shadow(color: .black.opacity(enabled && !configuration.isPressed ? 0.22 : 0), radius: 2, y: 2)
            .scaleEffect(x: configuration.isPressed ? 0.96 : 1, y: configuration.isPressed ? 0.9 : 1)
            .animation(configuration.isPressed ? .easeOut(duration: 0.07) : .spring(response: 0.3, dampingFraction: 0.42), value: configuration.isPressed)
    }
}

// MARK: - Ruined look (fallback when no `_ruined` art exists)

struct RuinedModifier: ViewModifier {
    var ruined: Bool
    var restoration: Double = 0
    func body(content: Content) -> some View {
        let r = ruined ? (1 - restoration * 0.6) : 0
        content
            .saturation(1 - 0.8 * r)
            .brightness(-0.12 * r)
    }
}

extension View {
    func ruined(_ ruined: Bool, restoration: Double = 0) -> some View { modifier(RuinedModifier(ruined: ruined, restoration: restoration)) }
}

// MARK: - Progress

/// System-driven progress for the current action: animates without our own timers (battery friendly).
struct ActionProgress: View {
    let start: Date
    let end: Date
    var tint: Color = Brand.Palette.moss
    var body: some View {
        ProgressView(timerInterval: start...max(end, start.addingTimeInterval(0.1)), countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
            .progressViewStyle(.linear)
            .tint(tint)
            .scaleEffect(x: 1, y: 2, anchor: .center)
            .padding(.horizontal, 4).padding(.vertical, 6)
            .background(Capsule().fill(Brand.Palette.woodDark.opacity(0.85)))
            .overlay(Capsule().strokeBorder(Brand.Palette.gold.opacity(0.7), lineWidth: 1))
    }
}

struct LevelBar: View {
    let progress: Double
    var tint: Color = Brand.Palette.moss
    var height: CGFloat = 9
    var label: String = ""
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Brand.Palette.woodDark.opacity(0.85))
                Capsule()
                    .fill(LinearGradient(colors: [tint.opacity(0.8), tint, tint.opacity(0.85)], startPoint: .top, endPoint: .bottom))
                    .frame(width: max(height - 3, (g.size.width - 3) * min(1, max(0, progress))))
                    .padding(1.5)
                    .animation(.spring(response: 0.6, dampingFraction: 0.75), value: progress)
            }
            .overlay(Capsule().strokeBorder(Brand.Palette.gold.opacity(0.7), lineWidth: 1))
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue("\(Int(progress * 100))%")
    }
}

// MARK: - Toasts

struct ToastStack: View {
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        VStack(spacing: 8) {
            ForEach(store.toasts) { t in
                HStack(spacing: 10) {
                    if let art = t.art, UIImage(named: art) != nil {
                        Image(art).resizable().scaledToFit().frame(width: 30, height: 30)
                    } else if let s = t.symbol {
                        Image(systemName: s).foregroundStyle(Brand.Palette.goldLight)
                    } else {
                        Image(systemName: "sparkle").foregroundStyle(Brand.Palette.goldLight)
                    }
                    Text(t.text).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.creamText).lineLimit(2)
                }
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(Capsule().fill(LinearGradient(colors: [Brand.Palette.wood, Brand.Palette.woodDark], startPoint: .top, endPoint: .bottom)).shadow(color: .black.opacity(0.4), radius: 8, y: 3))
                .overlay(Capsule().strokeBorder(t.style == .rare ? Brand.Palette.goldLight : Brand.Palette.gold.opacity(0.7), lineWidth: t.style == .rare ? 2 : 1.2))
                .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.9)))
                .accessibilityElement(children: .combine)
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.75), value: store.toasts)
        .padding(.top, 6)
    }
}

// MARK: - Helpers

struct CoinLabel: View {
    @Environment(\.onDark) private var onDark
    let amount: Int
    var body: some View {
        HStack(spacing: 5) {
            GameIcon(name: "ui_coin", fallback: "circle.circle.fill", size: 22)
                .pop(on: amount)
            Text(amount.formatted()).font(Brand.Typeface.number(.subheadline)).foregroundStyle(Color.text(onDark))
                .contentTransition(.numericText(value: Double(amount)))
                .animation(.snappy(duration: 0.35), value: amount)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("coins", amount.formatted()))
    }
}

struct ItemQtyRow: View {
    @Environment(GameStore.self) private var store
    let item: String
    let need: Int
    var have: Int? = nil
    var body: some View {
        let def = store.content.itemByID[item]
        HStack(spacing: 10) {
            ItemIcon(item: def, size: 34)
            Text(store.itemName(item)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
            Spacer()
            if let have {
                Text("\(min(have, need).formatted()) / \(need.formatted())")
                    .font(Brand.Typeface.number(.subheadline))
                    .foregroundStyle(have >= need ? Brand.Palette.moss : Brand.Palette.inkSoft)
            } else {
                Text("× \(need.formatted())").font(Brand.Typeface.number(.subheadline)).foregroundStyle(Brand.Palette.ink)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Wrapping layout for chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > w, x > 0 { x = 0; y += rowH + spacing; rowH = 0 }
            x += sz.width + spacing; rowH = max(rowH, sz.height)
        }
        return CGSize(width: w == .infinity ? x : w, height: y + rowH)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sz))
            x += sz.width + spacing; rowH = max(rowH, sz.height)
        }
    }
}

struct ItemChip: View {
    @Environment(GameStore.self) private var store
    let item: String
    let qty: Int
    var body: some View {
        HStack(spacing: 4) {
            ItemIcon(item: store.content.itemByID[item], size: 26)
            Text("\(qty.formatted())").font(Brand.Typeface.number(.subheadline)).foregroundStyle(Brand.Palette.ink)
        }
        .padding(.leading, 4).padding(.trailing, 10).padding(.vertical, 3)
        .background(Capsule().fill(Brand.Palette.paperDeep.opacity(0.85)))
        .overlay(Capsule().strokeBorder(Brand.Palette.line.opacity(0.8), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("a11y.item", store.itemName(item), qty))
    }
}

extension GameStore {
    func lockText(_ l: LockReason) -> String {
        switch l {
        case .level(let sk, let lv): return L("lock.level", skillName(sk), lv)
        case .building(let b): return L("lock.building", buildingName(b))
        case .zone(let z, let b): return L("lock.zone", buildingName(b), zoneName(z))
        case .friendship(let v, let lv): return L("lock.friendship", lv, villagerName(v))
        }
    }

    func unlockText(_ u: Unlock) -> String {
        let pct = { (v: Double?) in "\(Int(((v ?? 0) * 100).rounded()))%" }
        switch u.type {
        case "zone": return L("unlock.zone", zoneName(u.zone ?? ""))
        case "speedBonus": return L("unlock.speed", pct(u.value), skillName(u.skill ?? "all"))
        case "xpBonus": return L("unlock.xp", pct(u.value), skillName(u.skill ?? "all"))
        case "requestSlots": return L("unlock.slots", Int(u.value ?? 1))
        case "sellBonus": return L("unlock.sell", pct(u.value))
        case "cosmetic": return L("unlock.cosmetic", t(content.cosmetics.first { $0.id == u.id }?.name))
        case "doubleChance": return L("unlock.double", GameStore.percent(u.value ?? 0), skillName(u.skill ?? "all"))
        case "rareFind": return L("unlock.rare", GameStore.percent(u.value ?? 0))
        case "gearDrop": return L("unlock.gearDrop", GameStore.percent(u.value ?? 0))
        case "dropLuck": return L("unlock.dropLuck", GameStore.percent(u.value ?? 0))
        case "craftLuck": return L("unlock.craftLuck", GameStore.percent(u.value ?? 0))
        case "craftIlvl": return L("unlock.craftIlvl", Int(u.value ?? 0))
        case "giftChance": return L("unlock.giftChance", GameStore.percent(u.value ?? 0))
        case "bagSize": return L("unlock.bagSize", Int(u.value ?? 0))
        case "offlineHours": return L("unlock.offline", Int(u.value ?? 0))
        default: return t(u.text)
        }
    }

    func suggestionText(_ s: Suggestion) -> String {
        switch s {
        case .deliver(let r): return L("sug.deliver", villagerName(content.requestByID[r]?.villager ?? ""))
        case .restore(let b): return L("sug.restore", buildingName(b))
        case .upgrade(let b): return L("sug.upgrade", buildingName(b), engine.buildingLevel(b, state!) + 1)
        case .gatherFor(let b, let i, let n, _): return L("sug.gather.building", n.formatted(), itemName(i), buildingName(b))
        case .gatherForRequest(let r, let i, let n, _): return L("sug.gather.request", n.formatted(), itemName(i), villagerName(content.requestByID[r]?.villager ?? ""))
        case .craftFor(_, _, let i, let n, _): return L("sug.craft", n.formatted(), itemName(i))
        case .train(let sk, _, let next): return L("sug.train", skillName(sk), next.map(activityName) ?? "")
        case .grow(let i, let n, _): return n > 0 ? L("sug.grow", itemName(i), n.formatted()) : L("sug.grow.train", itemName(i))
        case .cook(let i, let n, _): return n > 0 ? L("sug.cook", itemName(i), n.formatted()) : L("sug.cook.train", itemName(i))
        case .pickActivity: return L("sug.pick")
        }
    }

    func suggestionArt(_ s: Suggestion) -> String {
        switch s {
        case .deliver(let r): return "villager_\(content.requestByID[r]?.villager ?? "")"
        case .restore(let b), .upgrade(let b): return buildingTileArt(b, restored: true)
        case .gatherFor(_, let i, _, _), .gatherForRequest(_, let i, _, _), .craftFor(_, _, let i, _, _): return "item_\(i)"
        case .train(_, let a, _): return content.activityByID[a].map { "item_\($0.primaryOutput)" } ?? ""
        case .grow(let i, _, _), .cook(let i, _, _): return "item_\(i)"
        case .pickActivity: return "char_farmer_idle"
        }
    }

    /// Tile art for a building in its current state: dedicated ruined art when it exists.
    func buildingTileArt(_ id: String, restored: Bool) -> String {
        if !restored, UIImage(named: "building_\(id)_ruined") != nil { return "building_\(id)_ruined" }
        return "building_\(id)"
    }

    /// Icon for an activity: its main product.
    func activityIcon(_ a: ActivityDef) -> ItemDef? { content.itemByID[a.primaryOutput] }
}

func formatDuration(_ seconds: Double) -> String {
    let f = DateComponentsFormatter()
    f.allowedUnits = seconds >= 3600 ? [.hour, .minute] : (seconds >= 60 ? [.minute] : [.second])
    f.unitsStyle = .full
    f.maximumUnitCount = 2
    var cal = Calendar.current
    cal.locale = Locale(identifier: Copy.language)
    f.calendar = cal
    return f.string(from: max(1, seconds)) ?? ""
}

func formatSeconds(_ s: Double) -> String {
    s < 10 ? String(format: "%.1f", s) : String(format: "%.0f", s)
}

/// Toasts live in their own window above everything (sheets included), and never take a touch.
@MainActor enum ToastWindow {
    private static var window: UIWindow?

    static func install(_ store: GameStore) {
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let host = UIHostingController(rootView: ToastLayer().environment(store))
        host.view.backgroundColor = .clear
        let w = UIWindow(windowScene: scene)
        w.rootViewController = host
        w.windowLevel = .alert + 1
        w.isUserInteractionEnabled = false
        w.isHidden = false
        window = w
    }
}

private struct ToastLayer: View {
    @Environment(GameStore.self) private var store
    var body: some View {
        ToastStack()
            .environment(\.locale, Locale(identifier: store.settings.language))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)
    }
}
