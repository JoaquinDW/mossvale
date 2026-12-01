import SwiftUI
import MossvaleEngine

/// Opening a villager's gift: a wrapped present that wiggles until tapped, then bursts open to show
/// what's inside and the villager's note.
struct GiftMomentView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let gift: PendingGift
    @State private var opened = false
    @State private var wiggle = false
    @State private var showContents = false

    private var name: String { store.villagerName(gift.villager) }
    private var line: String { store.t(store.engine.giftEntry(gift.entry)?.line) }

    var body: some View {
        ZStack {
            BoardBackground()
            VStack(spacing: 18) {
                HStack(spacing: 10) {
                    ArtImage(name: "villager_\(gift.villager)", contentMode: .fill)
                        .frame(width: 52, height: 52).clipShape(Circle())
                        .overlay(Circle().strokeBorder(Brand.Palette.gold, lineWidth: 2))
                        .accessibilityHidden(true)
                    Text(L("gift.from", name)).font(Brand.Typeface.display(.title2)).foregroundStyle(Brand.Palette.goldLight)
                }
                .padding(.top, 28)
                Spacer(minLength: 0)
                ZStack {
                    Circle().fill(RadialGradient(colors: [Brand.Palette.goldLight.opacity(opened ? 0.5 : 0.18), .clear],
                                                 center: .center, startRadius: 10, endRadius: 170))
                        .frame(width: 340, height: 340)
                    if !opened {
                        Button(action: open) {
                            GameIcon(name: "ui_gift", fallback: "gift.fill", size: 170, tint: Brand.Palette.goldLight)
                                .rotationEffect(.degrees(wiggle ? 5 : -5), anchor: .bottom)
                                .shadow(color: .black.opacity(0.45), radius: 10, y: 8)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L("gift.open"))
                        .transition(.scale(scale: 1.4).combined(with: .opacity))
                    } else {
                        contents.transition(.scale(scale: 0.7).combined(with: .opacity))
                        if !reduceMotion { Sparkles() }
                    }
                }
                .frame(height: 340)
                if opened {
                    Text("“\(line)”").font(.title3).italic().multilineTextAlignment(.center)
                        .foregroundStyle(Brand.Palette.creamText).padding(.horizontal, 28)
                        .opacity(showContents ? 1 : 0)
                } else {
                    Text(L("gift.tap")).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.creamText.opacity(0.8))
                }
                Spacer(minLength: 0)
                Group {
                    if opened {
                        Button(L("gift.thanks", name)) { dismiss() }
                            .buttonStyle(PrimaryButtonStyle(color: Brand.Palette.terracotta))
                            .opacity(showContents ? 1 : 0)
                    } else {
                        Button(L("gift.open"), action: open).buttonStyle(PrimaryButtonStyle(color: Brand.Palette.amber))
                    }
                }
                .padding(.horizontal, 24).padding(.bottom, 24)
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.35).repeatForever(autoreverses: true)) { wiggle = true }
        }
    }

    /// What was inside: items with their quantities, coins, and the keepsake if there was one.
    private var contents: some View {
        VStack(spacing: 14) {
            ForEach(gift.items, id: \.item) { it in
                VStack(spacing: 6) {
                    ItemIcon(item: store.content.itemByID[it.item], size: 110)
                        .shadow(color: .black.opacity(0.4), radius: 6, y: 4)
                    Text("\(it.qty) × \(store.itemName(it.item))").font(Brand.Typeface.title(.title3)).foregroundStyle(Brand.Palette.creamText)
                }
            }
            if gift.coins > 0 {
                HStack(spacing: 10) {
                    GameIcon(name: "ui_coin", fallback: "circle.circle.fill", size: 70)
                    Text(L("reward.coins", gift.coins.formatted())).font(Brand.Typeface.title(.title2)).foregroundStyle(Brand.Palette.goldLight)
                }
            }
            if let c = gift.cosmetic {
                VStack(spacing: 6) {
                    GameIcon(name: "ui_chest", fallback: "sparkles", size: 100)
                    Text(L("gift.keepsake", store.t(store.content.cosmetics.first { $0.id == c }?.name)))
                        .font(Brand.Typeface.title(.title3)).foregroundStyle(Brand.Palette.goldLight)
                    Text(L("gift.keepsake.note")).font(.caption).foregroundStyle(Brand.Palette.creamText.opacity(0.8))
                }
                .multilineTextAlignment(.center)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func open() {
        guard !opened else { return }
        store.openGift(gift)
        withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.6)) { opened = true }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.5).delay(0.35)) { showContents = true }
    }
}

/// Home: gifts waiting at the door.
struct GiftBanner: View {
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let gifts: [PendingGift]
    @State private var bob = false

    var body: some View {
        if let first = gifts.first {
            PaperCard(padding: 12) {
                HStack(spacing: 12) {
                    ZStack(alignment: .bottomTrailing) {
                        GameIcon(name: "ui_gift", fallback: "gift.fill", size: 54)
                            .rotationEffect(.degrees(bob ? 6 : -6), anchor: .bottom)
                        ArtImage(name: "villager_\(first.villager)", contentMode: .fill)
                            .frame(width: 26, height: 26).clipShape(Circle())
                            .overlay(Circle().strokeBorder(Brand.Palette.gold, lineWidth: 1.5))
                            .offset(x: 6, y: 4)
                    }
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(gifts.count == 1 ? L("gift.left", store.villagerName(first.villager)) : L("gift.waiting.many", gifts.count))
                            .font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                        Text(L("gift.waiting.sub")).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                    }
                    Spacer(minLength: 4)
                    Button(L("gift.open")) { store.showGift(first) }
                        .buttonStyle(SoftButtonStyle(color: Brand.Palette.amber))
                        .fixedSize()
                }
            }
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) { bob = true }
            }
        }
    }
}

/// Villager card: their gift is waiting.
struct VillagerGiftRow: View {
    @Environment(GameStore.self) private var store
    let gift: PendingGift
    var body: some View {
        HStack(spacing: 10) {
            GameIcon(name: "ui_gift", fallback: "gift.fill", size: 34)
            Text(L("gift.left", store.villagerName(gift.villager))).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
            Spacer(minLength: 4)
            Button(L("gift.open")) { store.showGift(gift) }
                .buttonStyle(SoftButtonStyle(color: Brand.Palette.amber))
                .fixedSize()
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 12).fill(Brand.Palette.wheat.opacity(0.45)))
    }
}

/// Villager sheet: how often they leave gifts, what they might bring now, and their keepsake.
struct VillagerGiftsInfo: View {
    @Environment(GameStore.self) private var store
    let villager: VillagerDef
    let state: GameState

    var body: some View {
        let chance = store.engine.giftChancePerHour(villager.id, state)
        let keepsake = (store.content.gifts?.entries ?? []).first { $0.villager == villager.id && $0.cosmetic != nil }
        let keepsakeName = keepsake?.cosmetic.flatMap { c in store.content.cosmetics.first { $0.id == c } }.map { store.t($0.name) } ?? ""
        let owned = keepsake?.cosmetic.map { state.cosmetics.contains($0) } ?? false
        PaperCard(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    GameIcon(name: "ui_gift", fallback: "gift.fill", size: 26)
                    Text(L("vill.gifts")).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                }
                if chance <= 0 {
                    Text(L("vill.gifts.none", villager.name)).font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
                } else {
                    Text(rateText(chance)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.moss)
                    let items = store.engine.possibleGifts(villager.id, state).compactMap(\.item)
                    if !items.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(Array(Set(items)).sorted(), id: \.self) { i in
                                ItemIcon(item: store.content.itemByID[i], size: 30).accessibilityLabel(store.itemName(i))
                            }
                        }
                    }
                    Text(L("vill.gifts.more")).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                }
                if keepsake != nil {
                    Label(owned ? L("vill.gifts.kept", keepsakeName) : L("vill.gifts.keepsake", keepsakeName),
                          systemImage: owned ? "checkmark.seal.fill" : "heart.circle")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(owned ? Brand.Palette.moss : Brand.Palette.terracotta)
                }
            }
        }
    }

    /// Expected wait between gifts ≈ cooldown + 1 / chance per hour.
    private func rateText(_ chance: Double) -> String {
        let hours = (store.content.gifts?.cooldownHours ?? 0) + 1 / chance
        let days = Int((hours / 24).rounded())
        return days <= 1 ? L("vill.gifts.day") : L("vill.gifts.days", days)
    }
}
