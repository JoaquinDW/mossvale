import SwiftUI
import MossvaleEngine

/// The most important screen: everything gained, what's new, and one obvious next step.
struct AwaySummarySheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let summary: AwaySummary
    @State private var shown = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                if summary.clockAdjusted { notice(L("away.clock"), symbol: "clock.arrow.circlepath") }
                if summary.cappedSeconds > 60 { notice(L("away.capped", formatDuration(summary.simulatedSeconds)), symbol: "basket.fill") }

                if !summary.rareFinds.isEmpty {
                    section(L("away.rare")) {
                        ForEach(summary.rareFinds, id: \.self) { i in
                            HStack(spacing: 12) {
                                ItemIcon(item: store.content.itemByID[i], size: 44)
                                Text(store.itemName(i)).font(.headline)
                                Spacer()
                                Image(systemName: "sparkles").foregroundStyle(Brand.Palette.honey)
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Brand.Palette.wheat.opacity(0.45)))
                        }
                    }
                }

                if !summary.levels.isEmpty {
                    section(L("away.levels")) {
                        ForEach(summary.levels, id: \.skill) { l in
                            HStack {
                                GameIcon(name: "skill_\(l.skill)", fallback: store.content.skillByID[l.skill]?.symbol ?? "leaf", size: 34)
                                Text(store.skillName(l.skill)).font(.subheadline.weight(.semibold))
                                Spacer()
                                Text("\(l.from) → \(l.to)").font(Brand.Typeface.number(.headline)).foregroundStyle(Brand.Palette.mossDeep)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }

                if summary.renown > 0 {
                    HStack(spacing: 12) {
                        GameIcon(name: "ui_tab_valley", fallback: "shield.fill", size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            if let top = summary.valleyLevels.max() {
                                Text(L("reward.valleyup", top)).font(.headline).foregroundStyle(Brand.Palette.ink)
                            }
                            Text(L("reward.renown", summary.renown)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.honey)
                        }
                        Spacer()
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Brand.Palette.wheat.opacity(0.35)))
                }

                if !summary.gifts.isEmpty, let s = store.state {
                    let waiting = summary.gifts.compactMap { v in s.gifts.first { $0.villager == v } }
                    section(L("away.gifts")) {
                        ForEach(waiting) { g in VillagerGiftRow(gift: g) }
                    }
                }

                if !summary.gear.isEmpty, let s = store.state {
                    section(L("away.gear")) {
                        ForEach(summary.gear.compactMap { id in s.gearBag.first { $0.id == id } }) { p in
                            GearRow(piece: p, state: s, compact: true)
                        }
                    }
                }

                if !summary.gained.isEmpty {
                    section(L("away.gathered")) {
                        FlowLayout(spacing: 8) {
                            ForEach(Array(summary.gained.prefix(24).enumerated()), id: \.element.item) { idx, g in
                                ItemChip(item: g.item, qty: g.qty)
                                    .scaleEffect(shown || reduceMotion ? 1 : 0.6)
                                    .opacity(shown || reduceMotion ? 1 : 0)
                                    .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.6).delay(Double(idx) * 0.04), value: shown)
                            }
                        }
                    }
                }

                if !summary.discoveries.isEmpty || !summary.unlockedActivities.isEmpty || !summary.finishedCrafts.isEmpty || !summary.masteryUps.isEmpty {
                    section(L("away.new")) {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(summary.discoveries, id: \.self) { i in line("item_\(i)", "book.closed.fill", store.itemName(i)) }
                            ForEach(summary.unlockedActivities, id: \.self) { a in
                                line(store.content.activityByID[a].map { "item_\($0.primaryOutput)" } ?? "ui_star", "lock.open.fill", L("toast.unlocked", store.activityName(a)))
                            }
                            if !summary.finishedCrafts.isEmpty {
                                line("ui_chest", "checkmark.circle.fill", L("toast.crafted", Set(summary.finishedCrafts).map(store.activityName).joined(separator: ", ")))
                            }
                            if !summary.masteryUps.isEmpty { line("ui_star", "star.fill", (summary.masteryUps.count == 1 ? L("away.mastery.one") : L("away.mastery", summary.masteryUps.count))) }
                        }
                    }
                }

                if !summary.switched.isEmpty {
                    ForEach(Array(summary.switched.enumerated()), id: \.offset) { _, s in
                        let missing = summary.ranOut.first { $0.activity == s.from }?.missing ?? ""
                        notice(L("away.switched", store.itemName(missing), store.activityName(s.to)), symbol: "arrow.triangle.swap")
                    }
                } else if let r = summary.ranOut.first {
                    notice(L("away.ranout", store.itemName(r.missing)), symbol: "basket")
                }

                if let n = summary.nextUnlock {
                    section(L("away.next")) {
                        let xp = store.state?.skillXP[n.skill] ?? 0
                        let total = store.content.xpTable.xp(forLevel: n.level)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L("away.next.detail", store.activityName(n.activity), store.skillName(n.skill), n.level, n.xpRemaining.formatted()))
                                .font(.subheadline)
                            LevelBar(progress: Double(xp) / Double(max(1, total)), tint: Brand.Palette.skill(n.skill), label: store.activityName(n.activity))
                        }
                    }
                }

                PaperCard(padding: 12) {
                    HStack(spacing: 12) {
                        ArtImage(name: store.suggestionArt(summary.suggestion)).frame(width: 44, height: 44).clipShape(Circle())
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L("home.suggested")).font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                            Text(store.suggestionText(summary.suggestion)).font(.subheadline.weight(.semibold))
                        }
                        Spacer()
                        Button(L("sug.go")) {
                            let s = summary.suggestion
                            store.collectSummary()
                            dismiss()
                            store.perform(s)
                        }
                        .buttonStyle(SoftButtonStyle())
                    }
                }

                Button(L("away.collect")) { store.collectSummary(); dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
            }
            .padding(20)
        }
        .background(PaperBackground())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear { shown = true }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RadialGradient(colors: [Color(hex: 0x2B5653), Brand.Palette.backdropDeep], center: .center, startRadius: 10, endRadius: 200)
                HStack(spacing: -20) {
                    ArtImage(name: store.currentZone.map { "zone_\($0)" } ?? "zone_garden_plots").frame(width: 150, height: 150)
                    ArtImage(name: "char_farmer_idle").frame(width: 60, height: 90).offset(y: 10)
                }
            }
            .frame(height: 160)
            .clipShape(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous).strokeBorder(Brand.Palette.woodLight, lineWidth: 2))
            .accessibilityHidden(true)
            Text(L("away.title")).font(Brand.Typeface.display(.title))
            Text(L("away.gone", formatDuration(summary.awaySeconds))).font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: title)
            c()
        }
    }

    private func line(_ icon: String, _ symbol: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            GameIcon(name: icon, fallback: symbol, size: 28, tint: Brand.Palette.moss)
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
        }
    }

    private func notice(_ text: String, symbol: String) -> some View {
        Label { Text(text).font(.footnote) } icon: { Image(systemName: symbol) }
            .foregroundStyle(Brand.Palette.inkSoft)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Brand.Palette.paperDeep.opacity(0.6)))
    }
}
