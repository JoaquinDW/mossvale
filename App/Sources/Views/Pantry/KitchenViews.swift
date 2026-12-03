import SwiftUI
import MossvaleEngine

/// Cooking and crafting, made obvious: what's being made right now, the recipes you can make (with exactly
/// what you have and what's missing), a one-tap way to go get a missing ingredient, and what comes later.
struct KitchenView: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var skill = "cooking"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            KitchenNowCard(state: state)
            SkillSwitch(selection: $skill, state: state)
            RecipeSections(skill: skill, state: state)
        }
        .onDisappear { store.markSeen((store.content.activitiesBySkill["cooking"] ?? []).map(\.id) + (store.content.activitiesBySkill["crafting"] ?? []).map(\.id)) }
    }
}

/// Cooking and crafting recipes for the farmer, as a screen under Crafts.
struct KitchenScreen: View {
    static let route = "kitchen"
    @Environment(GameStore.self) private var store
    var body: some View {
        ScrollView {
            if let s = store.state { KitchenView(state: s).padding(12) }
        }
        .environment(\.onDark, true)
        .background(BoardBackground())
        .navigationTitle(L("kitchen.title"))
    }
}

/// Entry to the recipes at the top of Crafts: what's cooking now and how many recipes are ready.
struct KitchenEntryCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    var body: some View {
        let fresh = store.newCount(recipes: true, state)
        let now = state.slots[0].queue.first.flatMap { store.content.activityByID[$0.activity] }
        PaperCard(padding: 12) {
            HStack(spacing: 12) {
                GameIcon(name: "skill_cooking", fallback: "flame.fill", size: 46).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(L("kitchen.title")).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                        if fresh > 0 { NewBadge(count: fresh) }
                    }
                    Text(now.map { L("kitchen.entry.now", store.t($0.name)) } ?? L("kitchen.entry.sub"))
                        .font(.caption).foregroundStyle(Brand.Palette.inkSoft).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(Brand.Palette.inkSoft)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Cooking / Crafting as two big buttons, each with its own "new" count.
private struct SkillSwitch: View {
    @Environment(GameStore.self) private var store
    @Binding var selection: String
    let state: GameState
    var body: some View {
        let fresh = store.newActivities(state)
        HStack(spacing: 8) {
            ForEach(["cooking", "crafting"], id: \.self) { sk in
                let on = selection == sk
                let n = (store.content.activitiesBySkill[sk] ?? []).filter { fresh.contains($0.id) }.count
                Button { selection = sk; store.feedback.play(.tap) } label: {
                    HStack(spacing: 8) {
                        GameIcon(name: "skill_\(sk)", fallback: store.content.skillByID[sk]?.symbol ?? "flame", size: 30)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(store.skillName(sk)).font(.subheadline.weight(.bold))
                            Text(L("lv", store.engine.level(sk, state))).font(.caption2.weight(.semibold)).opacity(0.8)
                        }
                        Spacer(minLength: 0)
                        if n > 0 { NewBadge(count: n) }
                    }
                    .foregroundStyle(on ? Brand.Palette.creamText : Brand.Palette.ink)
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? Brand.Palette.moss : Brand.Palette.card))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(on ? Brand.Palette.goldLight : Brand.Palette.line, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// What the farmer is making right now, what comes after, and where they go when it's done.
struct KitchenNowCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let q = state.slots[0].queue
        let back = state.slots[0].fallback.map(store.activityName)
        PaperCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                if let first = q.first, let a = store.content.activityByID[first.activity] {
                    Text(L("kitchen.now")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                    HStack(spacing: 12) {
                        ItemIcon(item: store.content.itemByID[a.primaryOutput], size: 48)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(store.t(a.name)).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                            Text(first.remaining.map { L("kitchen.left", $0) } ?? L("kitchen.untilout"))
                                .font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.moss)
                            if let cur = store.engine.currentAction(slot: 0, state), cur.activity.id == a.id {
                                let start = state.lastSimulatedAt.addingTimeInterval(-cur.elapsed)
                                ActionProgress(start: start, end: start.addingTimeInterval(cur.duration), tint: Brand.Palette.skill(a.skill))
                            }
                        }
                        Spacer(minLength: 4)
                        cancel(0)
                    }
                    if q.count > 1 {
                        Divider().overlay(Brand.Palette.line)
                        Text(L("kitchen.next")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                        ForEach(Array(q.enumerated()).dropFirst(), id: \.offset) { idx, e in
                            HStack(spacing: 10) {
                                ItemIcon(item: store.content.activityByID[e.activity].flatMap { store.content.itemByID[$0.primaryOutput] }, size: 28)
                                Text(store.activityName(e.activity)).font(.subheadline).foregroundStyle(Brand.Palette.ink)
                                Spacer()
                                Text(e.remaining.map { "× \($0)" } ?? "∞").font(Brand.Typeface.number(.subheadline)).foregroundStyle(Brand.Palette.ink)
                                cancel(idx)
                            }
                        }
                    }
                    if let back { Label(L("kitchen.after", back), systemImage: "arrow.uturn.backward").font(.caption).foregroundStyle(Brand.Palette.inkSoft) }
                } else {
                    HStack(spacing: 12) {
                        GameIcon(name: "skill_cooking", fallback: "flame", size: 46)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L("kitchen.free.title")).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                            Text(back.map { L("kitchen.free.sub", $0) } ?? L("kitchen.free.sub.idle"))
                                .font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                        }
                    }
                }
            }
        }
    }

    private func cancel(_ idx: Int) -> some View {
        Button { store.removeQueued(idx) } label: {
            Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(Brand.Palette.inkSoft)
                .frame(width: 36, height: 36)
        }
        .accessibilityLabel(L("cancel"))
    }
}

/// Recipes of one skill in three plain groups: ready to make, missing something, and later (locked).
struct RecipeSections: View {
    @Environment(GameStore.self) private var store
    let skill: String
    let state: GameState
    @State private var showAllLocked = false

    var body: some View {
        let all = store.content.activitiesBySkill[skill] ?? []
        let open = all.filter { store.engine.lockReason($0, state) == nil && !ownedTool($0) }
        let ready = open.filter { store.engine.maxCrafts($0, state) > 0 }
        let missing = open.filter { store.engine.maxCrafts($0, state) == 0 }
        let locked = all.filter { store.engine.lockReason($0, state) != nil }
        VStack(alignment: .leading, spacing: 10) {
            if !ready.isEmpty {
                SectionTitle(text: L("kitchen.ready"), trailing: "\(ready.count)")
                ForEach(ready) { a in RecipeCard(activity: a, state: state) }
            }
            if !missing.isEmpty {
                SectionTitle(text: L("kitchen.missing"), trailing: "\(missing.count)")
                ForEach(missing) { a in RecipeCard(activity: a, state: state) }
            }
            if !locked.isEmpty {
                SectionTitle(text: L("kitchen.soon"))
                PaperCard(padding: 6) {
                    VStack(spacing: 0) {
                        ForEach(showAllLocked ? locked : Array(locked.prefix(3))) { a in
                            HStack(spacing: 10) {
                                ItemIcon(item: store.content.itemByID[a.primaryOutput], size: 30, silhouette: !state.discovered.contains(a.primaryOutput))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(store.t(a.name)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                                    if let lock = store.engine.lockReason(a, state) {
                                        Label(store.lockText(lock), systemImage: "lock.fill").font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                                    }
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 6).padding(.vertical, 6)
                        }
                        if locked.count > 3 {
                            Button(showAllLocked ? L("kitchen.soon.less") : L("kitchen.soon.more", locked.count - 3)) {
                                withAnimation { showAllLocked.toggle() }
                            }
                            .font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.moss)
                            .padding(.vertical, 8)
                        }
                    }
                }
            }
        }
    }

    private func ownedTool(_ a: ActivityDef) -> Bool {
        store.content.itemByID[a.primaryOutput]?.tool != nil && state.count(a.primaryOutput) > 0
    }
}

/// One recipe: ingredients with "have / need", and either "make" buttons or a way to get what's missing.
struct RecipeCard: View {
    @Environment(GameStore.self) private var store
    let activity: ActivityDef
    let state: GameState

    var body: some View {
        let out = store.content.itemByID[activity.primaryOutput]
        let isTool = out?.tool != nil
        let max = isTool ? min(1, store.engine.maxCrafts(activity, state)) : store.engine.maxCrafts(activity, state)
        let full = state.slots[0].queue.count >= Engine.maxQueue
        let isNew = store.newActivities(state).contains(activity.id)
        PaperCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    ItemIcon(item: out, size: 56)
                        .frame(width: 64, height: 64)
                        .background(Circle().fill(Brand.Palette.paperDeep.opacity(0.7)))
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(store.t(out?.name)).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                            if isNew { NewBadge() }
                        }
                        Text("\(L("per.action", formatSeconds(store.engine.actionDuration(activity, state)))) · \(L("xp", store.engine.xpPerAction(activity, state).formatted()))")
                            .font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                        if isTool, let t = out?.tool {
                            Text(L("kitchen.tool", store.skillName(t.skill))).font(.caption).foregroundStyle(Brand.Palette.moss)
                        }
                    }
                }
                VStack(spacing: 6) {
                    ForEach(activity.inputs, id: \.item) { i in IngredientRow(item: i.item, need: i.qty, have: state.count(i.item)) }
                }
                actions(max: max, full: full)
            }
        }
    }

    @ViewBuilder private func actions(max: Int, full: Bool) -> some View {
        let cooking = activity.skill == "cooking"
        if max > 0 {
            if full {
                Label(L("kitchen.full", Engine.maxQueue), systemImage: "hourglass").font(.caption).foregroundStyle(Brand.Palette.terracotta)
            } else {
                HStack(spacing: 8) {
                    Button(L(cooking ? "kitchen.cook.one" : "kitchen.craft.one")) { store.enqueue(activity, count: 1) }
                        .buttonStyle(SoftButtonStyle())
                    if max > 1 {
                        Button(L(cooking ? "kitchen.cook.all" : "kitchen.craft.all", max)) { store.enqueue(activity, count: max) }
                            .buttonStyle(SoftButtonStyle(color: Brand.Palette.mossDeep))
                    }
                }
            }
        } else if let short = activity.inputs.first(where: { state.count($0.item) < $0.qty }) {
            let missing = short.qty - state.count(short.item)
            if let src = store.source(of: short.item) {
                Button {
                    store.fetch(short.item, missing: missing)
                } label: {
                    Label(src.kind == .gather ? L("kitchen.get", store.itemName(short.item)) : L("kitchen.get.make", store.itemName(short.item)),
                          systemImage: src.kind == .gather ? "basket.fill" : "flame.fill")
                }
                .buttonStyle(SoftButtonStyle(color: Brand.Palette.amber))
                .disabled(src.kind == .craft && (full || store.engine.maxCrafts(src, state) == 0))
            } else {
                Label(L("kitchen.get.none", store.itemName(short.item)), systemImage: "lock.fill").font(.caption).foregroundStyle(Brand.Palette.inkSoft)
            }
        }
    }
}

/// "🥕 Turnip      12 / 3 ✓" or "… 1 / 3 · 2 missing".
struct IngredientRow: View {
    @Environment(GameStore.self) private var store
    let item: String
    let need: Int
    let have: Int
    var body: some View {
        let ok = have >= need
        HStack(spacing: 10) {
            ItemIcon(item: store.content.itemByID[item], size: 28)
            Text(store.itemName(item)).font(.subheadline).foregroundStyle(Brand.Palette.ink)
            Spacer()
            if !ok {
                Text(L("kitchen.short", need - have)).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.terracotta)
            }
            Text("\(have.formatted()) / \(need)").font(Brand.Typeface.number(.subheadline))
                .foregroundStyle(ok ? Brand.Palette.moss : Brand.Palette.terracotta)
            Image(systemName: ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(ok ? Brand.Palette.moss : Brand.Palette.terracotta)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 8).fill((ok ? Brand.Palette.moss : Brand.Palette.terracotta).opacity(0.08)))
        .accessibilityElement(children: .combine)
    }
}

/// Small gold "New" pill (optionally with a count).
struct NewBadge: View {
    var count: Int? = nil
    var text: String? = nil
    var body: some View {
        Text(text ?? count.map { "\($0)" } ?? L("new"))
            .font(.caption2.weight(.heavy))
            .foregroundStyle(Brand.Palette.ink)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(Capsule().fill(Brand.Palette.goldLight))
            .overlay(Capsule().strokeBorder(Brand.Palette.amber, lineWidth: 1))
            .accessibilityLabel(L("new"))
    }
}
