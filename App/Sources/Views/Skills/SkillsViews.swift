import SwiftUI
import MossvaleEngine

struct SkillsView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        @Bindable var store = store
        NavigationStack(path: $store.skillPath) {
            ScrollView {
                if let s = store.state {
                    VStack(alignment: .leading, spacing: 10) {
                        NavigationLink(value: KitchenScreen.route) { KitchenEntryCard(state: s) }.buttonStyle(.plain)
                            .coachTarget("workshop")
                        NavigationLink(value: GearView.route) { GearEntryCard(state: s) }.buttonStyle(.plain)
                        NavigationLink(value: TalentTreeView.route) { TalentEntryCard(state: s) }.buttonStyle(.plain)
                        Text(L("skills.total", store.engine.totalLevel(s)))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.goldLight)
                        ForEach(Array(store.content.skills.enumerated()), id: \.element.id) { i, sk in
                            NavigationLink(value: sk.id) { SkillRow(skill: sk, state: s) }.buttonStyle(.plain)
                                .cascade(i)
                                .coachTarget(i == 0 ? "skill.first" : "skill.\(sk.id)")
                        }
                    }
                    .padding(12)
                }
            }
            .onAppear { store.coach.start(.skills) }
            .background(BoardBackground())
            .navigationTitle(L("skills.title"))
            .navigationDestination(for: String.self) { id in
                if id == GearView.route { GearView() }
                else if id == KitchenScreen.route { KitchenScreen() }
                else if id == TalentTreeView.route { TalentTreeView() }
                else { SkillDetailView(skillID: id) }
            }
        }
    }
}

struct SkillRow: View {
    @Environment(GameStore.self) private var store
    let skill: SkillDef
    let state: GameState
    var body: some View {
        let lv = store.engine.level(skill.id, state)
        let xp = state.skillXP[skill.id] ?? 0
        let next = store.engine.nextUnlock(skill.id, state)
        let active = state.slots.contains { s in s.currentActivity.flatMap { store.content.activityByID[$0]?.skill } == skill.id }
        PaperCard(padding: 10) {
            HStack(spacing: 12) {
                GameIcon(name: "skill_\(skill.id)", fallback: skill.symbol, size: 52, tint: Brand.Palette.skill(skill.id))
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(store.t(skill.name)).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                        let fresh = (store.content.activitiesBySkill[skill.id] ?? []).filter { store.newActivities(state).contains($0.id) }.count
                        if fresh > 0 { NewBadge(text: fresh == 1 ? L("skills.new.one") : L("skills.new", fresh)) }
                        if active {
                            Text(L("doing")).font(.caption2.weight(.bold)).foregroundStyle(Brand.Palette.creamText)
                                .padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(Brand.Palette.moss))
                        }
                        Spacer()
                        Text(L("lv", lv)).font(Brand.Typeface.number(.headline)).foregroundStyle(Brand.Palette.ink)
                    }
                    LevelBar(progress: store.content.xpTable.progress(xp: xp), tint: Brand.Palette.skill(skill.id),
                             label: "\(store.t(skill.name)) \(L("level", lv))")
                    Text(next.map { L("skills.next", store.activityName($0.activity), $0.level) } ?? L("skills.allunlocked"))
                        .font(.caption).foregroundStyle(Brand.Palette.inkSoft).lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct SkillDetailView: View {
    @Environment(GameStore.self) private var store
    let skillID: String

    var body: some View {
        if let s = store.state, let sk = store.content.skillByID[skillID] {
            let lv = store.engine.level(skillID, s)
            let acts = store.content.activitiesBySkill[skillID] ?? []
            let lock = store.engine.zoneLock(sk.zone, s)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center, spacing: 12) {
                        ArtImage(name: "zone_\(sk.zone)")
                            .frame(width: 150, height: 150)
                            .saturation(lock == nil ? 1 : 0.3)
                            .shadow(color: .black.opacity(0.5), radius: 8, y: 4)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(store.zoneName(sk.zone)).font(Brand.Typeface.title(.title3)).foregroundStyle(Brand.Palette.creamText)
                            Text(store.t(store.content.zoneByID[sk.zone]?.description)).font(.caption).foregroundStyle(Brand.Palette.creamText.opacity(0.8))
                            HStack(spacing: 6) {
                                GameIcon(name: "skill_\(skillID)", fallback: sk.symbol, size: 26)
                                Text(L("level", lv)).font(Brand.Typeface.number(.headline)).foregroundStyle(Brand.Palette.goldLight)
                            }
                            LevelBar(progress: store.content.xpTable.progress(xp: s.skillXP[skillID] ?? 0), tint: Brand.Palette.skill(skillID),
                                     label: "\(store.t(sk.name)) \(L("level", lv))")
                            if let tool = store.engine.bestTool(skillID, s) {
                                HStack(spacing: 4) {
                                    ItemIcon(item: tool, size: 22)
                                    Text(store.t(tool.name)).font(.caption).foregroundStyle(Brand.Palette.creamText.opacity(0.85))
                                }
                            }
                        }
                    }
                    if let lock { Label(store.lockText(lock), systemImage: "lock.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.goldLight) }
                    // Only the farmer's own crafts use the work queue; dishes are cooked on the stoves.
                    if acts.first?.kind == .craft, acts.first?.isWorkerActivity == true {
                        // Same kitchen as the Kitchen tab, for this one craft.
                        KitchenNowCard(state: s)
                        RecipeSections(skill: skillID, state: s)
                    } else {
                        SectionTitle(text: L("skill.activities"))
                        ForEach(acts) { a in ActivityCard(activity: a, state: s) }
                    }
                }
                .padding(12)
                .environment(\.onDark, true)
            }
            .background(BoardBackground())
            .navigationTitle(store.t(sk.name))
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { store.feedback.setAmbient(sk.zone) }
            .onDisappear { store.markSeen(acts.map(\.id)) }
        }
    }
}

struct ActivityCard: View {
    @Environment(GameStore.self) private var store
    let activity: ActivityDef
    let state: GameState

    var body: some View {
        let lock = store.engine.lockReason(activity, state)
        let running = state.slots.firstIndex { $0.currentActivity == activity.id }
        let mastery = store.engine.masteryLevel(activity.id, state)
        let mp = store.engine.masteryProgress(activity.id, state)
        let out = store.activityIcon(activity)
        PaperCard(padding: 10) {
            HStack(alignment: .top, spacing: 12) {
                ZStack(alignment: .topTrailing) {
                    ItemIcon(item: out, size: 56, silhouette: lock != nil && !state.discovered.contains(activity.primaryOutput))
                        .frame(width: 66, height: 66)
                        .background(Circle().fill(Brand.Palette.paperDeep.opacity(0.7)))
                        .overlay(Circle().strokeBorder(running != nil ? Brand.Palette.moss : Brand.Palette.line.opacity(0.7), lineWidth: running != nil ? 2.5 : 1))
                    if lock != nil { GameIcon(name: "ui_lock", fallback: "lock.fill", size: 22, tint: Brand.Palette.inkSoft) }
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(store.t(activity.name)).font(Brand.Typeface.title(.headline)).foregroundStyle(lock == nil ? Brand.Palette.ink : Brand.Palette.inkSoft)
                        if store.newActivities(state).contains(activity.id) { NewBadge() }
                        Spacer()
                        Text(L("lv", activity.level)).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                    }
                    if let lock {
                        Text(store.lockText(lock)).font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
                    } else {
                        HStack(spacing: 12) {
                            // Station work grows or cooks on its own clock, so a per-item time would mislead.
                            if activity.isWorkerActivity {
                                HStack(spacing: 3) {
                                    GameIcon(name: "ui_hourglass", fallback: "clock", size: 18)
                                    Text(L("per.action", formatSeconds(store.engine.actionDuration(activity, state))))
                                }
                            }
                            HStack(spacing: 3) {
                                GameIcon(name: "ui_xp", fallback: "arrow.up.circle", size: 18)
                                Text(L("xp", store.engine.xpPerAction(activity, state).formatted()))
                            }
                        }
                        .font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                        if !activity.inputs.isEmpty {
                            HStack(spacing: 6) {
                                Text(L("needs")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                                ForEach(activity.inputs, id: \.item) { i in
                                    ItemChip(item: i.item, qty: i.qty).opacity(state.count(i.item) >= i.qty ? 1 : 0.55)
                                }
                            }
                        }
                        let extras = activity.outputs.dropFirst()
                        if !extras.isEmpty {
                            HStack(spacing: 4) {
                                ForEach(Array(extras), id: \.item) { o in
                                    ItemIcon(item: store.content.itemByID[o.item], size: 22, silhouette: !state.discovered.contains(o.item))
                                }
                            }
                            .accessibilityLabel(L("rare"))
                        }
                        HStack(spacing: 6) {
                            GameIcon(name: "ui_star", fallback: "star.fill", size: 16)
                            Text(L("mastery", mastery)).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.honey)
                            if let next = mp.next {
                                let prev = mastery == 0 ? 0 : store.content.balance.masteryThresholds[mastery - 1]
                                LevelBar(progress: Double(mp.count - prev) / Double(max(1, next - prev)), tint: Brand.Palette.gold, height: 6, label: L("mastery.title"))
                            } else {
                                Text(L("mastery.max")).font(.caption2).foregroundStyle(Brand.Palette.inkSoft)
                            }
                        }
                        actions(running: running)
                    }
                }
            }
        }
    }

    @ViewBuilder private func actions(running: Int?) -> some View {
        let canStart = store.engine.missingInput(activity, state) == nil
        HStack {
            if let station = activity.station {
                // Crops grow in the garden and dishes cook on the stoves; the farmer doesn't do these.
                Label(L("station.\(station)"), systemImage: station == "garden" ? "leaf.fill" : "flame.fill")
                    .font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.moss)
                Spacer(minLength: 6)
                Button(L("station.open.\(station)")) { store.openFarm(station == "garden" ? .garden : .stoves) }
                    .buttonStyle(SoftButtonStyle())
            } else if activity.kind == .gather {
                Button(running == 0 ? L("doing") : L("start")) { store.start(activity) }
                    .buttonStyle(SoftButtonStyle())
                    .disabled(running == 0 || !canStart)
                if state.isPro {
                    Button(L("home.helper")) { store.start(activity, slot: 1) }
                        .buttonStyle(SoftButtonStyle(color: Brand.Palette.honey))
                        .disabled(running == 1 || !canStart)
                }
            } else {
                let max = store.engine.maxCrafts(activity, state)
                Menu {
                    ForEach([1, 10, 50, 100].filter { $0 <= max }, id: \.self) { n in
                        Button("× \(n)") { store.enqueue(activity, count: n) }
                    }
                    Button(L("pantry.untilout")) { store.enqueue(activity, count: nil) }
                } label: {
                    Label(L("pantry.add"), systemImage: "plus")
                }
                .buttonStyle(SoftButtonStyle())
                .disabled(!canStart || state.slots[0].queue.count >= Engine.maxQueue)
                Text(canStart ? L("pantry.canmake", max) : L("pantry.cantmake")).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
            }
            Spacer()
        }
    }
}
