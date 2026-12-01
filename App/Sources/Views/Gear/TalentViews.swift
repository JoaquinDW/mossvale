import SwiftUI
import MossvaleEngine

/// Oficios: entry card for the talent tree, with points waiting to be spent.
struct TalentEntryCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    var body: some View {
        let n = store.engine.talentPointsAvailable(state)
        PaperCard(padding: 12) {
            HStack(spacing: 12) {
                GameIcon(name: "ui_tab_valley", fallback: "leaf.circle.fill", size: 46)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(L("tal.title")).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                    }
                    Text(n == 1 ? L("tal.card.point") : n > 1 ? L("tal.card.points", n) : L("tal.card.none"))
                        .font(.caption.weight(n > 0 ? .bold : .regular)).foregroundStyle(n > 0 ? Brand.Palette.moss : Brand.Palette.inkSoft)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(Brand.Palette.inkSoft)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The tree: points, five branches as big tabs, tiers that open as you spend in a branch, and a reset.
struct TalentTreeView: View {
    static let route = "@talents"
    @Environment(GameStore.self) private var store
    @State private var branchID = "harvest"
    @State private var confirmReset = false

    var body: some View {
        if let s = store.state, let t = store.content.talents {
            let branch = t.branches.first { $0.id == branchID } ?? t.branches[0]
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header(s)
                    branchTabs(t, s)
                    Text(store.t(branch.description)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.creamText.opacity(0.85))
                    ForEach(t.tiers.indices, id: \.self) { tier in
                        tierSection(tier, branch: branch, s)
                    }
                    if store.engine.talentPointsSpent(s) > 0 {
                        Button(L("tal.respec", store.engine.respecCost(s).formatted())) { confirmReset = true }
                            .buttonStyle(SoftButtonStyle(color: Brand.Palette.woodLight))
                            .disabled(s.coins < store.engine.respecCost(s))
                            .padding(.top, 6)
                    }
                }
                .padding(12)
                .environment(\.onDark, true)
            }
            .background(BoardBackground())
            .navigationTitle(L("tal.title"))
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog(L("tal.respec", store.engine.respecCost(s).formatted()), isPresented: $confirmReset, titleVisibility: .visible) {
                Button(L("tal.respec", store.engine.respecCost(s).formatted()), role: .destructive) { store.respecTalents() }
            } message: { Text(L("tal.respec.confirm")) }
        }
    }

    private func header(_ s: GameState) -> some View {
        let n = store.engine.talentPointsAvailable(s)
        return PaperCard(padding: 12) {
            HStack(spacing: 14) {
                Text("\(n)").font(Brand.Typeface.display(.largeTitle)).foregroundStyle(n > 0 ? Brand.Palette.moss : Brand.Palette.inkSoft)
                    .frame(minWidth: 50)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("tal.points")).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                    Text(L("tal.howto")).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                    Text(L("tal.spent", store.engine.talentPointsSpent(s))).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                }
            }
        }
    }

    private func branchTabs(_ t: TalentsDef, _ s: GameState) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(t.branches) { b in
                    let on = b.id == branchID
                    let spent = store.engine.pointsSpent(inBranch: b, s)
                    Button { withAnimation { branchID = b.id }; store.feedback.play(.tap) } label: {
                        VStack(spacing: 3) {
                            GameIcon(name: b.art, fallback: "leaf", size: 34)
                            Text(store.t(b.name)).font(.caption.weight(.bold)).lineLimit(1).minimumScaleFactor(0.8)
                            Text("\(spent)").font(.caption2.weight(.heavy)).opacity(spent > 0 ? 1 : 0.5)
                        }
                        .foregroundStyle(on ? Brand.Palette.ink : Brand.Palette.creamText)
                        .frame(width: 66).padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? Brand.Palette.goldLight : Color.black.opacity(0.25)))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Brand.Palette.goldLight.opacity(on ? 1 : 0.4), lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    @ViewBuilder private func tierSection(_ tier: Int, branch: TalentsDef.Branch, _ s: GameState) -> some View {
        let nodes = branch.nodes.filter { $0.tier == tier }
        if let first = nodes.first {
            let need = store.engine.tierRequirement(first)
            let open = store.engine.isTierOpen(first, in: branch, s)
            VStack(alignment: .leading, spacing: 8) {
                if tier > 0 && !open {
                    Label(L("tal.tier.locked", need - store.engine.pointsSpent(inBranch: branch, s)), systemImage: "lock.fill")
                        .font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.goldLight)
                        .padding(.leading, 8).padding(.top, 4)
                }
                ForEach(nodes) { n in TalentNodeCard(node: n, open: open, state: s) }
            }
            .opacity(open ? 1 : 0.6)
        }
    }
}

/// One talent: name, rank pips, what each point gives and what you have now, and a +1 button.
struct TalentNodeCard: View {
    @Environment(GameStore.self) private var store
    let node: TalentsDef.Node
    let open: Bool
    let state: GameState

    var body: some View {
        let rank = store.engine.talentRank(node.id, state)
        let can = store.engine.canLearn(node.id, state)
        PaperCard(padding: 10) {
            HStack(alignment: .top, spacing: 10) {
                ZStack {
                    Circle().fill(node.isKeystone ? Brand.Palette.goldLight : Brand.Palette.paperDeep.opacity(0.7))
                    Image(systemName: node.isKeystone ? "star.fill" : icon).font(.system(size: 18, weight: .bold))
                        .foregroundStyle(node.isKeystone ? Brand.Palette.amber : Brand.Palette.wood)
                }
                .frame(width: 42, height: 42)
                .overlay(Circle().strokeBorder(rank > 0 ? Brand.Palette.moss : Brand.Palette.line, lineWidth: rank > 0 ? 2.5 : 1))
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(store.t(node.name)).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                        if node.isKeystone {
                            Text(L("tal.keystone")).font(.caption2.weight(.heavy)).foregroundStyle(Brand.Palette.amber)
                        }
                    }
                    HStack(spacing: 3) {
                        ForEach(0..<node.maxRank, id: \.self) { i in
                            Circle().fill(i < rank ? Brand.Palette.moss : Brand.Palette.line.opacity(0.4)).frame(width: 9, height: 9)
                        }
                        Text("\(rank)/\(node.maxRank)").font(.caption2.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft).padding(.leading, 4)
                    }
                    ForEach(Array(node.effects.enumerated()), id: \.offset) { _, e in
                        Text("\(node.maxRank > 1 ? L("tal.perrank") + ": " : "")\(store.unlockText(e))")
                            .font(.subheadline).foregroundStyle(Brand.Palette.ink)
                    }
                    if rank > 0 && node.maxRank > 1 {
                        ForEach(Array(node.effects.enumerated()), id: \.offset) { _, e in
                            let total = { var u = e; u.value = (e.value ?? 0) * Double(rank); return u }()
                            Text("\(L("tal.now")): \(store.unlockText(total))").font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.moss)
                        }
                    }
                }
                Spacer(minLength: 4)
                if rank >= node.maxRank {
                    Text(L("tal.maxed")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.moss)
                } else {
                    Button(L("tal.learn")) { store.learnTalent(node.id) }
                        .buttonStyle(SoftButtonStyle(color: Brand.Palette.moss))
                        .disabled(!can)
                        .accessibilityLabel("\(store.t(node.name)) +1")
                }
            }
        }
        .overlay(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous)
            .strokeBorder(Brand.Palette.goldLight, lineWidth: node.isKeystone ? 2 : 0))
    }

    private var icon: String {
        switch node.effects.first?.type {
        case "speedBonus": return "hare.fill"
        case "xpBonus": return "arrow.up.circle.fill"
        case "doubleChance": return "square.on.square.fill"
        case "rareFind", "dropLuck", "craftLuck": return "sparkles"
        case "gearDrop": return "shippingbox.fill"
        case "craftIlvl": return "hammer.fill"
        case "giftChance": return "gift.fill"
        case "bagSize": return "bag.fill"
        case "sellBonus": return "dollarsign.circle.fill"
        default: return "leaf.fill"
        }
    }
}
