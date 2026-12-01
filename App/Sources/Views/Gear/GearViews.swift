import SwiftUI
import MossvaleEngine

/// Oficios: the entry card. Shows the four slots at a glance.
struct GearEntryCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    var body: some View {
        let fresh = store.newGearCount(state)
        PaperCard(padding: 12) {
            HStack(spacing: 12) {
                ArtImage(name: "char_farmer_idle").frame(width: 46, height: 62).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(L("gear.title")).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                        if fresh > 0 { NewBadge(count: fresh) }
                    }
                    HStack(spacing: 6) {
                        ForEach(store.engine.equippedSlots, id: \.self) { slot in
                            GearSlotIcon(piece: store.engine.equippedPiece(slot, state), slot: slot, size: 38)
                        }
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(Brand.Palette.inkSoft)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L("gear.title"))
    }
}

/// A piece's icon on a rarity-coloured tile, or an empty slot.
struct GearSlotIcon: View {
    @Environment(GameStore.self) private var store
    let piece: GearPiece?
    let slot: String
    var size: CGFloat = 52
    var body: some View {
        let color = piece.map { Brand.Palette.rarity($0.rarity) } ?? Brand.Palette.line
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                .fill(LinearGradient(colors: [color.opacity(piece == nil ? 0.12 : 0.35), color.opacity(piece == nil ? 0.05 : 0.15)], startPoint: .top, endPoint: .bottom))
            RoundedRectangle(cornerRadius: size * 0.22, style: .continuous).strokeBorder(color, lineWidth: piece == nil ? 1 : 2)
            if let piece, let base = store.engine.gearBase(piece) {
                ArtImage(name: base.art, fallback: .symbol(Self.symbol(slot), color)).padding(size * 0.1)
            } else {
                Image(systemName: Self.symbol(slot)).font(.system(size: size * 0.38)).foregroundStyle(Brand.Palette.inkSoft.opacity(0.5))
            }
        }
        .frame(width: size, height: size)
    }
    static func symbol(_ slot: String) -> String {
        switch slot { case "hat": return "graduationcap.fill"; case "gloves": return "hand.raised.fill"; case "boots": return "shoeprints.fill"; default: return "seal.fill" }
    }
}

/// Equipment, stats and the workshop forge.
struct GearView: View {
    /// Navigation value used by the Skills stack.
    static let route = "@gear"
    @Environment(GameStore.self) private var store
    @State private var slotFilter: String? = nil
    @State private var statsSkill = "farming"
    @State private var confirmSalvage: GearPiece?

    var body: some View {
        if let s = store.state {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    equipped(s)
                    StatsCard(skill: $statsSkill, state: s)
                    bag(s)
                    forge(s)
                }
                .padding(12)
                .environment(\.onDark, true)
            }
            .background(BoardBackground())
            .navigationTitle(L("gear.title"))
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if let cur = s.slots.first?.currentActivity.flatMap({ store.content.activityByID[$0]?.skill }) { statsSkill = cur }
                #if DEBUG
                // `-MVDebugReveal 1` shows the workshop reveal for the best piece in the bag.
                if UserDefaults.standard.bool(forKey: "MVDebugReveal") { store.gearReveal = s.gearBag.max { $0.rarity < $1.rarity } }
                #endif
            }
            .onDisappear { store.markGearSeen() }
            .confirmationDialog(L("gear.salvage", confirmSalvage.map { store.engine.salvageValue($0).formatted() } ?? ""),
                                isPresented: Binding(get: { confirmSalvage != nil }, set: { if !$0 { confirmSalvage = nil } }), titleVisibility: .visible) {
                Button(L("gear.salvage", confirmSalvage.map { store.engine.salvageValue($0).formatted() } ?? ""), role: .destructive) {
                    if let p = confirmSalvage { store.salvage(p) }
                }
            } message: { Text(confirmSalvage.map { "\(store.gearName($0)) · \(store.rarityName($0.rarity))" } ?? "") }
            .sheet(item: Binding(get: { store.gearReveal }, set: { store.gearReveal = $0 })) { p in GearRevealView(piece: p).presentationDetents([.medium, .large]) }
        }
    }

    // What you wear: four big slots; tap one to see only that slot's pieces below.
    private func equipped(_ s: GameState) -> some View {
        PaperCard(padding: 12) {
            HStack(spacing: 10) {
                ForEach(store.engine.equippedSlots, id: \.self) { slot in
                    let on = slotFilter == slot
                    Button { withAnimation { slotFilter = on ? nil : slot } } label: {
                        VStack(spacing: 4) {
                            GearSlotIcon(piece: store.engine.equippedPiece(slot, s), slot: slot, size: 64)
                                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Brand.Palette.goldLight, lineWidth: on ? 3 : 0))
                            Text(L("slot.\(slot)")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.ink)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder private func bag(_ s: GameState) -> some View {
        let cap = store.content.gear?.bagSize ?? 30
        let pieces = s.gearBag.filter { slotFilter == nil || store.engine.slot(of: $0) == slotFilter }
            .sorted { (s.equipped.values.contains($0.id) ? 1 : 0, store.engine.gearScore($0)) > (s.equipped.values.contains($1.id) ? 1 : 0, store.engine.gearScore($1)) }
        SectionTitle(text: L("gear.bag"), trailing: "\(s.gearBag.count)/\(cap)")
        HStack(spacing: 6) {
            chip(nil, L("slot.all"))
            ForEach(store.engine.equippedSlots, id: \.self) { chip($0, L("slot.\($0)")) }
        }
        if s.gearBag.count >= cap {
            Label(L("gear.bag.full"), systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(Brand.Palette.goldLight)
        }
        if s.gearBag.isEmpty {
            Text(L("gear.bag.empty")).font(.subheadline).foregroundStyle(Brand.Palette.creamText.opacity(0.85))
        }
        ForEach(pieces) { p in
            GearRow(piece: p, state: s, onSalvage: { p.rarity >= 2 ? (confirmSalvage = p) : store.salvage(p) })
        }
        let low = s.gearBag.filter { $0.rarity <= 1 && !s.equipped.values.contains($0.id) }
        if low.count > 1 {
            Button(L("gear.salvage.low", low.reduce(0) { $0 + store.engine.salvageValue($1) }.formatted())) { store.salvageAll(upTo: 1) }
                .buttonStyle(SoftButtonStyle(color: Brand.Palette.woodLight))
        }
    }

    private func chip(_ slot: String?, _ title: String) -> some View {
        let on = slotFilter == slot
        return Button { withAnimation { slotFilter = slot } } label: {
            Text(title).font(.caption.weight(.bold))
                .foregroundStyle(on ? Brand.Palette.ink : Brand.Palette.creamText)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(Capsule().fill(on ? Brand.Palette.goldLight : Color.black.opacity(0.25)))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private func forge(_ s: GameState) -> some View {
        SectionTitle(text: L("gear.forge"))
        if let b = store.content.gear?.craftRequires, !s.isRestored(b) {
            Label(store.lockText(.building(b)), systemImage: "lock.fill").font(.subheadline).foregroundStyle(Brand.Palette.goldLight)
        } else {
            Text(L("gear.forge.sub")).font(.caption).foregroundStyle(Brand.Palette.creamText.opacity(0.8))
        }
        let bases = (store.content.gear?.bases ?? []).filter { slotFilter == nil || $0.slot == slotFilter }.sorted { $0.craft.level < $1.craft.level }
        let workshopReady = store.engine.canCraftGear(s)
        // Until the Workshop is restored, a short preview is enough (the lock is said once above).
        ForEach(workshopReady ? bases : Array(bases.prefix(3))) { base in
            ForgeRow(base: base, state: s, showLock: workshopReady)
        }
        if !workshopReady && bases.count > 3 {
            Text(L("prev.more", bases.count - 3)).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.creamText.opacity(0.8))
        }
    }
}

/// One piece in the bag: name in its rarity colour, its lines, better/worse than what you wear, and actions.
struct GearRow: View {
    @Environment(GameStore.self) private var store
    let piece: GearPiece
    let state: GameState
    var onSalvage: () -> Void = {}
    var compact = false

    var body: some View {
        let slot = store.engine.slot(of: piece)
        let worn = state.equipped[slot] == piece.id
        let current = store.engine.equippedPiece(slot, state)
        let delta = store.engine.gearScore(piece) - (current.map { store.engine.gearScore($0) } ?? 0)
        let isNew = !store.seenGear.contains(piece.id)
        PaperCard(padding: 10) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 10) {
                    GearSlotIcon(piece: piece, slot: slot, size: 54)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(store.gearName(piece)).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.rarity(piece.rarity))
                                .brightness(-0.12)
                            if isNew && !compact { NewBadge() }
                        }
                        Text(L("gear.ilvl", store.rarityName(piece.rarity), piece.ilvl)).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                        ForEach(Array(piece.stats.enumerated()), id: \.offset) { i, st in
                            Text(store.statText(st)).font(.subheadline.weight(i == 0 ? .bold : .regular)).foregroundStyle(Brand.Palette.ink)
                        }
                    }
                    Spacer(minLength: 0)
                    if !worn && !compact {
                        Label(delta >= 0 ? L("gear.better") : L("gear.worse"), systemImage: delta >= 0 ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                            .font(.caption.weight(.bold)).foregroundStyle(delta >= 0 ? Brand.Palette.moss : Brand.Palette.terracotta)
                            .labelStyle(.titleAndIcon)
                    }
                }
                if !compact {
                    HStack(spacing: 8) {
                        if worn {
                            Label(L("gear.worn"), systemImage: "checkmark.seal.fill").font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.moss)
                            Spacer()
                            Button(L("gear.takeoff")) { store.unequip(slot) }.buttonStyle(SoftButtonStyle(color: Brand.Palette.woodLight))
                        } else {
                            Button(L("gear.equip")) { store.equip(piece) }.buttonStyle(SoftButtonStyle())
                            Spacer()
                            Button(L("gear.salvage", store.engine.salvageValue(piece).formatted()), action: onSalvage)
                                .buttonStyle(SoftButtonStyle(color: Brand.Palette.woodLight))
                        }
                    }
                }
            }
        }
    }
}

/// Workshop recipe for a base piece: cost at your level, and a Make button.
struct ForgeRow: View {
    @Environment(GameStore.self) private var store
    let base: GearDef.Base
    let state: GameState
    var showLock = true
    var body: some View {
        let lock = store.engine.gearCraftLock(base, state)
        let cost = store.engine.gearCraftCost(base, state)
        let can = lock == nil && store.engine.canAffordGear(base, state)
        PaperCard(padding: 10) {
            HStack(alignment: .top, spacing: 10) {
                ArtImage(name: base.art).frame(width: 46, height: 46).saturation(lock == nil ? 1 : 0.2).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.t(base.name)).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.ink)
                    Text(base.skills.map { $0 == "all" ? L("stat.allskills") : store.skillName($0) }.joined(separator: ", "))
                        .font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                    if let lock {
                        if showLock { Label(store.lockText(lock), systemImage: "lock.fill").font(.caption).foregroundStyle(Brand.Palette.inkSoft) }
                    } else {
                        FlowLayout(spacing: 6) {
                            CoinLabel(amount: cost.coins).font(.caption).opacity(state.coins >= cost.coins ? 1 : 0.5)
                            ForEach(cost.items, id: \.item) { i in
                                ItemChip(item: i.item, qty: i.qty).opacity(state.count(i.item) >= i.qty ? 1 : 0.45)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
                if lock == nil {
                    Button(L("gear.forge.make")) { store.craftGear(base) }
                        .buttonStyle(SoftButtonStyle(color: Brand.Palette.amber))
                        .disabled(!can)
                }
            }
        }
    }
}

/// Every bonus on one craft, with where it comes from.
struct StatsCard: View {
    @Environment(GameStore.self) private var store
    @Binding var skill: String
    let state: GameState

    var body: some View {
        let st = store.engine.skillStats(skill, state)
        PaperCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("stats.title")).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(store.content.skills) { sk in
                            let on = sk.id == skill
                            Button { skill = sk.id } label: {
                                GameIcon(name: "skill_\(sk.id)", fallback: sk.symbol, size: 30)
                                    .padding(5)
                                    .background(Circle().fill(on ? Brand.Palette.goldLight : Brand.Palette.paperDeep.opacity(0.6)))
                                    .overlay(Circle().strokeBorder(on ? Brand.Palette.amber : .clear, lineWidth: 2))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(store.skillName(sk.id))
                        }
                    }
                }
                Text(store.skillName(skill)).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                block(L("stats.speed"), total: st.effectiveSpeed, st.speed, "hare.fill")
                block(L("stats.xp"), total: st.total(st.xp), st.xp, "arrow.up.circle.fill")
                block(L("stats.double"), total: st.total(st.double), st.double, "square.on.square.fill")
                block(L("stats.rare"), total: st.total(st.rare), st.rare, "sparkles")
                Text(L("stats.mastery")).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
            }
        }
    }

    private func block(_ title: String, total: Double, _ lines: [StatSource], _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Label(title, systemImage: symbol).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.ink)
                Spacer()
                Text(total > 0 ? "+" + GameStore.percent(total) : "—").font(Brand.Typeface.number(.subheadline))
                    .foregroundStyle(total > 0 ? Brand.Palette.moss : Brand.Palette.inkSoft)
            }
            ForEach(lines) { src in
                HStack {
                    Text(sourceName(src.kind)).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                    Spacer()
                    Text("+" + GameStore.percent(src.value)).font(.caption.monospacedDigit()).foregroundStyle(Brand.Palette.inkSoft)
                }
                .padding(.leading, 26)
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 10).fill(Brand.Palette.paperDeep.opacity(0.35)))
    }

    private func sourceName(_ k: StatSource.Kind) -> String {
        switch k {
        case .building(let b): return store.buildingName(b)
        case .valley: return L("stats.valley")
        case .page(let p): return store.t(store.content.collections.first { $0.id == p }?.name)
        case .gear(let id): return state.gearBag.first { $0.id == id }.map(store.gearName) ?? ""
        case .tool(let i): return store.itemName(i)
        case .talent(let n): return store.talentName(n)
        }
    }
}

/// The moment a piece comes out of the workshop: its rarity glows, then you decide to wear it or keep it.
struct GearRevealView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let piece: GearPiece
    @State private var shown = false

    var body: some View {
        let color = Brand.Palette.rarity(piece.rarity)
        ZStack {
            BoardBackground()
            VStack(spacing: 14) {
                Text(L("gear.reveal.title")).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.creamText.opacity(0.8))
                    .padding(.top, 36)
                ZStack {
                    Circle().fill(RadialGradient(colors: [color.opacity(shown ? 0.7 : 0.1), .clear], center: .center, startRadius: 5, endRadius: 120))
                        .frame(width: 240, height: 240)
                    if let base = store.engine.gearBase(piece) { ArtImage(name: base.art).frame(width: 120, height: 120).scaleEffect(shown ? 1 : 0.6) }
                    if shown && !reduceMotion && piece.rarity >= 2 { Sparkles() }
                }
                .frame(height: 200)
                Text(store.gearName(piece)).font(Brand.Typeface.display(.title2)).foregroundStyle(color).brightness(0.15)
                Text(L("gear.ilvl", store.rarityName(piece.rarity), piece.ilvl)).font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.creamText)
                VStack(spacing: 4) {
                    ForEach(Array(piece.stats.enumerated()), id: \.offset) { i, st in
                        Text(store.statText(st)).font(i == 0 ? .headline : .subheadline).foregroundStyle(Brand.Palette.creamText)
                    }
                }
                .opacity(shown ? 1 : 0)
                Spacer(minLength: 8)
                HStack(spacing: 10) {
                    Button(L("gear.reveal.keep")) { dismiss() }.buttonStyle(SoftButtonStyle(color: Brand.Palette.woodLight))
                    Button(L("gear.reveal.wear")) { store.equip(piece); dismiss() }.buttonStyle(PrimaryButtonStyle())
                }
                .padding(.horizontal, 20).padding(.bottom, 20)
            }
        }
        .onAppear { withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.6)) { shown = true } }
    }
}
