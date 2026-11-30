import SwiftUI
import MossvaleEngine

struct BuildingSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let buildingID: String

    var body: some View {
        if let b = store.content.buildingByID[buildingID], let s = store.state {
            let restored = s.isRestored(b.id)
            let deposits = s.buildings[b.id] ?? BuildingProgress()
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ZStack {
                            RadialGradient(colors: [Color(hex: 0x2B5653), Brand.Palette.backdropDeep], center: .center, startRadius: 10, endRadius: 220)
                            ArtImage(name: store.buildingTileArt(b.id, restored: restored))
                                .ruined(!restored && !store.buildingTileArt(b.id, restored: false).hasSuffix("_ruined"))
                                .padding(12)
                                .shadow(color: .black.opacity(0.5), radius: 10, y: 6)
                        }
                        .frame(height: 280)
                        .clipShape(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous).strokeBorder(Brand.Palette.woodLight, lineWidth: 2))
                        .accessibilityLabel(L(restored ? "a11y.restored" : "a11y.ruined", store.t(b.name)))
                        HStack {
                            Text(store.t(b.name)).font(Brand.Typeface.display(.title)).foregroundStyle(Brand.Palette.ink)
                            Spacer()
                            Text(restored ? L("bld.restored") : L("bld.ruined")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.creamText)
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .background(Capsule().fill(restored ? Brand.Palette.moss : Brand.Palette.woodLight))
                        }
                        if restored {
                            Text(store.t(b.story)).font(.body).italic().foregroundStyle(Brand.Palette.inkSoft)
                        }
                        PaperCard {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionTitle(text: L("bld.unlocks"))
                                ForEach(Array(b.unlocks.enumerated()), id: \.offset) { _, u in
                                    HStack(spacing: 8) {
                                        GameIcon(name: "ui_star", fallback: "sparkle", size: 20)
                                        Text(store.unlockText(u)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                                    }
                                }
                            }
                        }
                        if !restored {
                            if let lock = store.engine.requirementsMet(b.requires, s) {
                                HStack(spacing: 8) {
                                    GameIcon(name: "ui_lock", fallback: "lock.fill", size: 22)
                                    Text(store.lockText(lock)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                                }
                            }
                            PaperCard {
                                VStack(alignment: .leading, spacing: 10) {
                                    SectionTitle(text: L("bld.materials"),
                                                 trailing: L("bld.progress", "\(Int(store.engine.buildingProgress(b, s) * 100))%"))
                                    ForEach(b.cost.items, id: \.item) { c in
                                        let dep = deposits.deposited[c.item] ?? 0
                                        VStack(alignment: .leading, spacing: 4) {
                                            ItemQtyRow(item: c.item, need: c.qty, have: dep + s.count(c.item))
                                            LevelBar(progress: Double(dep) / Double(c.qty), tint: Brand.Palette.gold, height: 6, label: L("bld.brought"))
                                        }
                                    }
                                    HStack(spacing: 10) {
                                        GameIcon(name: "ui_coin", fallback: "circle.circle.fill", size: 34)
                                        Text(L("bld.coins")).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                                        Spacer()
                                        Text("\(min(b.cost.coins, deposits.coinsDeposited + s.coins).formatted()) / \(b.cost.coins.formatted())")
                                            .font(Brand.Typeface.number(.subheadline)).foregroundStyle(Brand.Palette.ink)
                                    }
                                }
                            }
                            if store.engine.isBuildingAvailable(b, s) {
                                Button(store.engine.canRestore(b, s) ? L("bld.restore") : L("bld.contribute")) {
                                    store.contribute(b)
                                    if store.state?.isRestored(b.id) == true { dismiss() }
                                }
                                .buttonStyle(PrimaryButtonStyle(color: store.engine.canRestore(b, s) ? Brand.Palette.terracotta : Brand.Palette.moss))
                            }
                        }
                    }
                    .padding(16)
                }
                .background(PaperBackground())
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(L("close")) { dismiss() }.tint(Brand.Palette.wood) } }
            }
        }
    }
}

/// The big emotional moment: the ruined tile dissolves into the restored one, a warm glow, the story is told.
struct RestorationMomentView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let buildingID: String
    @State private var progress: Double = 0
    @State private var showText = false

    var body: some View {
        if let b = store.content.buildingByID[buildingID] {
            ZStack {
                BoardBackground()
                VStack(spacing: 18) {
                    Spacer()
                    ZStack {
                        Circle().fill(RadialGradient(colors: [Brand.Palette.goldLight.opacity(0.55 * progress), .clear], center: .center, startRadius: 10, endRadius: 200))
                            .frame(width: 400, height: 400)
                        ArtImage(name: store.buildingTileArt(b.id, restored: false))
                            .ruined(!store.buildingTileArt(b.id, restored: false).hasSuffix("_ruined"))
                            .opacity(1 - progress)
                        ArtImage(name: "building_\(b.id)")
                            .opacity(progress)
                            .scaleEffect(0.96 + 0.04 * progress)
                        if !reduceMotion && progress >= 1 { Sparkles() }
                    }
                    .frame(height: 320)
                    .padding(.horizontal)
                    .accessibilityHidden(true)
                    VStack(spacing: 10) {
                        Text(L("bld.moment", store.t(b.name))).font(Brand.Typeface.display(.title)).foregroundStyle(Brand.Palette.goldLight).multilineTextAlignment(.center)
                        Text(store.t(b.story)).font(.body).italic().multilineTextAlignment(.center).foregroundStyle(Brand.Palette.creamText)
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(b.unlocks.enumerated()), id: \.offset) { _, u in
                                HStack(spacing: 8) {
                                    GameIcon(name: "ui_star", fallback: "sparkle", size: 20)
                                    Text(store.unlockText(u)).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.creamText)
                                }
                            }
                        }
                        .padding(.top, 4)
                    }
                    .padding(.horizontal, 28)
                    .opacity(showText ? 1 : 0)
                    Spacer()
                    Button(L("continue")) { dismiss() }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.horizontal, 24)
                        .opacity(showText ? 1 : 0)
                }
                .padding(.bottom, 24)
            }
            .onAppear {
                if reduceMotion { progress = 1; showText = true; return }
                withAnimation(.easeInOut(duration: 2.0).delay(0.4)) { progress = 1 }
                withAnimation(.easeOut(duration: 0.8).delay(1.8)) { showText = true }
            }
        }
    }
}

/// A short burst of warm sparkles (finite: no idle animation left running).
struct Sparkles: View {
    @State private var go = false
    var body: some View {
        ZStack {
            ForEach(0..<16, id: \.self) { i in
                let angle = Double(i) / 16 * 2 * .pi
                Image(systemName: i % 3 == 0 ? "sparkle" : "star.fill")
                    .font(.system(size: CGFloat(10 + (i % 4) * 4)))
                    .foregroundStyle(i % 2 == 0 ? Brand.Palette.goldLight : Brand.Palette.creamText)
                    .offset(x: go ? cos(angle) * 170 : 0, y: go ? sin(angle) * 130 : 0)
                    .opacity(go ? 0 : 1)
            }
        }
        .onAppear { withAnimation(.easeOut(duration: 1.6)) { go = true } }
        .allowsHitTesting(false)
    }
}
