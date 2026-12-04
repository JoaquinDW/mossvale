import SwiftUI
import MossvaleEngine

/// One farm area made of structures (the workshop, the corral, the outings): the ones you own with their posts,
/// then the ones you can build, then the ones still ahead. Same loop as the beds: tap an empty post, pick a job
/// and how long, come back and collect (sweep a finger across the posts to collect several).
struct StationFamilyView: View {
    @Environment(GameStore.self) private var store
    let family: String
    let state: GameState

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let now = ctx.date
            let sts = store.engine.structures(in: family)
            let owned = sts.filter { store.engine.isOwned($0, state) }
            let buyable = sts.filter { !store.engine.isOwned($0, state) && store.engine.structureLock($0, state) == nil }
            let locked = sts.filter { store.engine.structureLock($0, state) != nil }
            let ready = store.engine.readyPosts(state, family: family, at: now)
            let again = store.repeatable(family: family, state)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    if again > 0 {
                        Button(L("station.repeat", again)) { store.repeatAll(family: family) }
                            .buttonStyle(SoftButtonStyle(color: Brand.Palette.woodLight))
                    }
                    if ready > 0 {
                        Button(L("station.collectAll", ready)) { store.collectAll(family: family) }
                            .buttonStyle(SoftButtonStyle(color: Brand.Palette.moss))
                    }
                }
                .frame(height: 38)
                ForEach(owned) { st in StructureCard(structure: st, state: state, now: now) }
                if !buyable.isEmpty {
                    SectionTitle(text: L("station.available"))
                    ForEach(buyable) { st in StructureOffer(structure: st, state: state, locked: nil) }
                }
                if !locked.isEmpty {
                    SectionTitle(text: L("station.ahead"))
                    ForEach(locked) { st in StructureOffer(structure: st, state: state, locked: store.engine.structureLock(st, state)) }
                }
                Label(L("station.tip"), systemImage: "sparkles")
                    .font(.caption).foregroundStyle(Brand.Palette.creamText.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// A structure you own: its picture and name, then its posts.
struct StructureCard: View {
    @Environment(GameStore.self) private var store
    let structure: StationsDef.Structure
    let state: GameState
    let now: Date
    @State private var picking: PostPick?
    @State private var selectedTrip: (activity: String, length: Double, post: Int)?
    @State private var pops: [Int: [Pop]] = [:]
    @State private var frames: [Int: CGRect] = [:]
    @State private var sweep: Sweep?

    struct PostPick: Identifiable { let id: Int }
    struct Pop: Identifiable, Equatable { let id = UUID(); let result: PostResult }
    struct Sweep { var at: CGPoint; var visited: Set<Int> = []; var notes = 0 }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 4)

    var body: some View {
        let posts = store.engine.posts(structure, state)
        let anyReady = posts.contains { store.engine.phase($0, at: now).isReady }
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ArtImage(name: structure.art, contentMode: .fit).frame(width: 46, height: 46)
                    .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
                VStack(alignment: .leading, spacing: 1) {
                    Text(store.t(structure.name)).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.creamText)
                    Text(store.t(structure.desc)).font(.caption).foregroundStyle(Brand.Palette.creamText.opacity(0.8)).lineLimit(2)
                }
                Spacer(minLength: 0)
                if structure.skill == "fishing", let i = posts.firstIndex(where: { $0.job == nil }) {
                    Button { picking = PostPick(id: i) } label: { Label(L("station.cast"), systemImage: "figure.fishing") }
                        .buttonStyle(SoftButtonStyle(color: Brand.Palette.creek))
                }
            }
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(posts.indices, id: \.self) { i in
                    PostTile(post: posts[i], structure: structure, index: i, now: now, pops: pops[i] ?? []) { tap(i, posts[i]) }
                        .contextMenu { upgradeButton(i, posts[i]) }
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("posts.\(structure.id)")) } action: { frames[i] = $0 }
                        .scaleEffect(sweep?.visited.contains(i) == true ? 0.94 : 1)
                        .animation(.spring(response: 0.25, dampingFraction: 0.45), value: sweep?.visited.contains(i) == true)
                }
                if let price = store.engine.nextPostPrice(structure, state) {
                    NewPostTile(price: price, coins: state.coins) { store.buyPost(structure.id) }
                }
            }
            .coordinateSpace(.named("posts.\(structure.id)"))
            .overlay(alignment: .topLeading) {
                if let sw = sweep {
                    GameIcon(name: "ui_basket", fallback: "basket.fill", size: 50)
                        .rotationEffect(.degrees(-24))
                        .shadow(color: .black.opacity(0.45), radius: 4, y: 3)
                        .position(x: sw.at.x + 18, y: sw.at.y - 28)
                        .allowsHitTesting(false)
                }
            }
            .highPriorityGesture(sweepGesture, including: anyReady ? .all : .subviews)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous).fill(.black.opacity(0.24)))
        .overlay(RoundedRectangle(cornerRadius: Brand.Metrics.corner, style: .continuous).strokeBorder(Brand.Palette.gold.opacity(0.55), lineWidth: 1.5))
        .sheet(item: $picking, onDismiss: {
            // Present the cast from MainTabs after the picker has closed.
            guard let trip = selectedTrip else { return }
            selectedTrip = nil
            store.startJob(trip.activity, length: trip.length, structure: structure.id, post: trip.post)
        }) { p in
            JobPicker(structureID: structure.id, post: p.id) { activity, length in
                if store.engine.startsWithCast(activity) {
                    selectedTrip = (activity.id, length, p.id)
                } else {
                    store.startJob(activity.id, length: length, structure: structure.id, post: p.id)
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private func tap(_ i: Int, _ p: Post) {
        switch store.engine.phase(p, at: now) {
        case .empty: picking = PostPick(id: i); store.feedback.play(.tap)
        case .working: store.offerFinish(.post(structure: structure.id, index: i), activity: p.job)
        case .ready: if let r = store.collectJob(structure: structure.id, post: i) { addPop(i, r) }
        }
    }

    private var sweepGesture: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named("posts.\(structure.id)"))
            .onChanged { g in
                if sweep == nil { withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { sweep = Sweep(at: g.location) } }
                sweep?.at = g.location
                guard let i = frames.first(where: { $0.value.insetBy(dx: 4, dy: 4).contains(g.location) })?.key,
                      sweep?.visited.contains(i) == false else { return }
                sweep?.visited.insert(i)
                guard let p = store.engine.posts(structure, store.state ?? state)[safeIndex: i], store.engine.phase(p, at: .now).isReady,
                      let r = store.collectJob(structure: structure.id, post: i, quiet: true) else { return }
                addPop(i, r)
                store.feedback.harvestNote(sweep?.notes ?? 0)
                sweep?.notes += 1
            }
            .onEnded { _ in withAnimation(.easeOut(duration: 0.2)) { sweep = nil } }
    }

    @ViewBuilder private func upgradeButton(_ i: Int, _ p: Post) -> some View {
        if let cost = store.engine.upgradeCost(p) {
            let pct = Int(((store.engine.stations?.yieldPerLevel ?? 0) * 100).rounded())
            Button { store.upgradePost(structure.id, post: i) } label: {
                Label(L("post.upgrade", p.level + 1, pct, cost.formatted()), systemImage: "arrow.up.circle")
            }
            .disabled(state.coins < cost)
        }
    }

    private func addPop(_ i: Int, _ r: PostResult) {
        let p = Pop(result: r)
        pops[i, default: []].append(p)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { pops[i]?.removeAll { $0 == p } }
    }
}

/// One post: what it's making, how long is left, and a glow when it's ready (gold while fresh).
private struct PostTile: View {
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let post: Post
    let structure: StationsDef.Structure
    let index: Int
    let now: Date
    let pops: [StructureCard.Pop]
    let action: () -> Void

    var body: some View {
        let phase = store.engine.phase(post, at: now)
        let item = (post.job ?? post.lastJob).flatMap { store.content.activityByID[$0] }.flatMap { store.content.itemByID[$0.primaryOutput] }
        let t = reduceMotion ? 0 : now.timeIntervalSinceReferenceDate
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack {
                    switch phase {
                    case .empty:
                        ArtImage(name: structure.art).opacity(0.45).saturation(0.4).padding(4)
                        Image(systemName: "plus.circle.fill").font(.system(size: 24, weight: .bold)).foregroundStyle(Brand.Palette.goldLight)
                            .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                    case .working(let p, _):
                        Circle().trim(from: 0, to: p).stroke(Brand.Palette.goldLight, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                            .rotationEffect(.degrees(-90)).padding(6)
                        Circle().stroke(Brand.Palette.woodDark.opacity(0.5), lineWidth: 4).padding(6)
                        ItemIcon(item: item, size: 34)
                            .rotationEffect(.degrees(reduceMotion ? 0 : 4 * sin(t * 2 + Double(index))))
                    case .ready(let freshLeft):
                        ItemIcon(item: item, size: 42)
                            .shadow(color: freshLeft > 0 ? Brand.Palette.goldLight.opacity(0.9) : .black.opacity(0.5), radius: freshLeft > 0 ? 6 : 2)
                            .offset(y: -4 - 4 * abs(sin(t * 2.6 + Double(index))))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                footer(phase)
            }
            .padding(6)
            .background(shape.fill(.black.opacity(0.2)))
            .overlay(shape.strokeBorder(phase.isFresh ? Brand.Palette.goldLight : Brand.Palette.gold.opacity(0.25), lineWidth: phase.isFresh ? 2 : 1))
            .overlay(alignment: .topLeading) {
                if post.level > 1 {
                    Text(L("garden.level", post.level))
                        .font(.system(size: 10, weight: .heavy, design: .rounded)).foregroundStyle(Brand.Palette.ink)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(Brand.Palette.goldLight)).padding(5)
                }
            }
            .overlay { ForEach(pops) { p in PostPop(result: p.result) } }
            .aspectRatio(0.86, contentMode: .fit)
        }
        .buttonStyle(BedPress())
        .accessibilityLabel(a11y(phase, item: item))
    }

    @ViewBuilder private func footer(_ phase: PostPhase) -> some View {
        switch phase {
        case .empty: pill(L("post.choose"), fill: Brand.Palette.goldLight, text: Brand.Palette.ink)
        case .working(_, let remaining): pill(clock(remaining), fill: Brand.Palette.woodDark.opacity(0.9), text: Brand.Palette.creamText)
        case .ready(let freshLeft):
            if freshLeft > 0 { pill(L("garden.fresh", clock(freshLeft)), fill: Brand.Palette.goldLight, text: Brand.Palette.ink) }
            else { pill(L("garden.ready"), fill: Brand.Palette.moss, text: Brand.Palette.creamText) }
        }
    }

    private func pill(_ s: String, fill: Color, text: Color) -> some View {
        Text(s).font(.system(size: 12, weight: .heavy, design: .rounded)).monospacedDigit()
            .foregroundStyle(text).lineLimit(1).minimumScaleFactor(0.55)
            .frame(maxWidth: .infinity).frame(height: 18)
            .background(Capsule().fill(fill))
    }

    private func a11y(_ phase: PostPhase, item: ItemDef?) -> String {
        let name = item.map { store.itemName($0.id) } ?? ""
        switch phase {
        case .empty: return L("post.choose")
        case .working(_, let r): return L("garden.a11y.growing", name, formatDuration(r))
        case .ready: return L("garden.a11y.ripe", name)
        }
    }
}

/// "+12" rising out of a post, with any rare find beside it.
private struct PostPop: View {
    @Environment(GameStore.self) private var store
    let result: PostResult
    @State private var up = false
    var body: some View {
        HStack(spacing: 3) {
            Text("+\(result.qty)").font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(result.fresh ? Brand.Palette.goldLight : Brand.Palette.creamText)
            ItemIcon(item: store.content.itemByID[result.item], size: 22)
            if let extra = result.extras.keys.sorted().first { ItemIcon(item: store.content.itemByID[extra], size: 18) }
        }
        .shadow(color: .black.opacity(0.8), radius: 2, y: 1)
        .scaleEffect(up ? 1.15 : 0.6)
        .offset(y: up ? -44 : 0)
        .opacity(up ? 0 : 1)
        .onAppear { withAnimation(.easeOut(duration: 1.2)) { up = true } }
        .allowsHitTesting(false)
    }
}

private struct NewPostTile: View {
    let price: Int
    let coins: Int
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: "plus").font(.system(size: 22, weight: .heavy)).foregroundStyle(Brand.Palette.goldLight)
                Text(L("station.newPost")).font(.caption2.weight(.heavy)).foregroundStyle(Brand.Palette.creamText).multilineTextAlignment(.center)
                CoinLabel(amount: price).environment(\.onDark, true).frame(height: 18)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.black.opacity(0.18)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).foregroundStyle(Brand.Palette.gold.opacity(0.6)))
            .aspectRatio(0.86, contentMode: .fit)
            .opacity(coins >= price ? 1 : 0.6)
        }
        .buttonStyle(BedPress())
        .disabled(coins < price)
    }
}

/// A structure you don't have yet: what it makes, and its price (or what it's waiting for).
private struct StructureOffer: View {
    @Environment(GameStore.self) private var store
    let structure: StationsDef.Structure
    let state: GameState
    let locked: LockReason?

    var body: some View {
        PaperCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    ArtImage(name: structure.art).frame(width: 52, height: 52).saturation(locked == nil ? 1 : 0.2)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(store.t(structure.name)).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                            if locked == nil, structure.price > 0 {
                                Text("·").foregroundStyle(Brand.Palette.inkSoft)
                                CoinLabel(amount: structure.price)
                            }
                        }
                        Text(store.t(structure.desc)).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                    }
                    Spacer(minLength: 0)
                }
                FlowLayout(spacing: 6) {
                    ForEach(structure.jobs.prefix(5), id: \.self) { j in
                        if let a = store.content.activityByID[j] {
                            HStack(spacing: 4) {
                                ItemIcon(item: store.activityIcon(a), size: 18, silhouette: !state.discovered.contains(a.primaryOutput) && locked != nil)
                                Text(store.itemName(a.primaryOutput)).font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                            }
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Capsule().fill(Brand.Palette.paperDeep.opacity(0.55)))
                        }
                    }
                    if structure.jobs.count > 5 {
                        Text("+\(structure.jobs.count - 5)").font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Capsule().fill(Brand.Palette.paperDeep.opacity(0.55)))
                    }
                }
                if let locked {
                    Label(store.lockText(locked), systemImage: "lock.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft)
                } else {
                    Button { store.buyStructure(structure.id) } label: {
                        Label(L("station.build", structure.price.formatted()), systemImage: "hammer.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryButtonStyle(color: Brand.Palette.moss))
                    .disabled(state.coins < structure.price)
                }
            }
        }
        .opacity(locked == nil ? 1 : 0.8)
    }
}

/// Pick what a post makes and for how long. Longer jobs give more (a little less per minute): good before you leave.
struct JobPicker: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let structureID: String
    let post: Int
    let selectJob: (ActivityDef, Double) -> Void

    var body: some View {
        NavigationStack {
            if let s = store.state, let st = store.engine.structure(structureID) {
                let level = store.engine.posts(st, s)[safeIndex: post]?.level ?? 1
                let jobs = st.jobs.compactMap { store.content.activityByID[$0] }
                    .filter { store.engine.jobLock($0, in: st, s) == nil || $0.level <= store.engine.level($0.skill, s) + 10 }
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        if let p = store.engine.posts(st, s)[safeIndex: post], let cost = store.engine.upgradeCost(p) {
                            let pct = Int(((store.engine.stations?.yieldPerLevel ?? 0) * 100).rounded())
                            Button { store.upgradePost(structureID, post: post) } label: {
                                Label(L("post.upgrade", p.level + 1, pct, cost.formatted()), systemImage: "arrow.up.circle.fill").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(SoftButtonStyle(color: Brand.Palette.amber))
                            .disabled(s.coins < cost)
                        }
                        ForEach(Array(jobs.enumerated()), id: \.element.id) { n, a in
                            row(a, st, level: level, s).cascade(n)
                        }
                    }
                    .padding(14)
                }
                .gameSheet(store.t(st.name), subtitle: L(st.skill == "fishing" ? "job.pick.fishing" : "job.pick.how"),
                           icon: st.art, symbol: "hammer.fill")
            }
        }
    }

    @ViewBuilder private func row(_ a: ActivityDef, _ st: StationsDef.Structure, level: Int, _ s: GameState) -> some View {
        let lock = store.engine.jobLock(a, in: st, s)
        let fishing = store.engine.startsWithCast(a)
        PaperCard(padding: 10) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    ItemIcon(item: store.activityIcon(a), size: 42, silhouette: lock != nil && !s.discovered.contains(a.primaryOutput))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.itemName(a.primaryOutput)).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
                        if let lock {
                            Label(store.lockText(lock), systemImage: "lock.fill").font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.amber)
                        } else if !a.inputs.isEmpty {
                            HStack(spacing: 4) {
                                Text(L("needs")).font(.caption.weight(.bold)).foregroundStyle(Brand.Palette.inkSoft)
                                ForEach(a.inputs, id: \.item) { i in ItemChip(item: i.item, qty: i.qty) }
                                Text(L("job.each")).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                if lock == nil {
                    ScrollView(.horizontal) {
                        HStack(spacing: 6) {
                            ForEach(store.engine.jobLengths(a, s), id: \.self) { len in
                                let ok = store.engine.canAffordJob(a, length: len, s)
                                Button {
                                    selectJob(a, len)
                                    dismiss()
                                } label: {
                                    VStack(spacing: 1) {
                                        Text(formatDuration(len)).font(.caption.weight(.heavy))
                                        Text("×\(store.engine.jobYield(a, length: len, level: level, s).formatted())").font(Brand.Typeface.number(.caption2))
                                    }
                                    .foregroundStyle(ok ? Brand.Palette.creamText : Brand.Palette.inkSoft)
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(Capsule().fill(ok ? Brand.Palette.moss : Brand.Palette.paperDeep))
                                    .overlay(Capsule().strokeBorder(ok ? Brand.Palette.goldLight.opacity(0.8) : Brand.Palette.line.opacity(0.6), lineWidth: 1.2))
                                }
                                .buttonStyle(SquishButtonStyle())
                                .disabled(!ok)
                                .accessibilityHint(fishing ? L("job.pick.cast.hint") : "")
                            }
                            // Not enough for a full batch: make what the materials allow.
                            let k = store.engine.affordableActions(a, s)
                            if !a.inputs.isEmpty, !store.engine.isSingleJob(a), k > 0,
                               let first = store.engine.jobLengths(a, s).first, k < store.engine.jobActions(a, length: first, s) {
                                Button {
                                    store.startJob(a.id, actions: k, structure: st.id, post: post)
                                    dismiss()
                                } label: {
                                    VStack(spacing: 1) {
                                        Text(formatDuration(store.engine.secondsFor(actions: k, a, s))).font(.caption.weight(.heavy))
                                        Text(L("job.all", k)).font(Brand.Typeface.number(.caption2))
                                    }
                                    .foregroundStyle(Brand.Palette.ink)
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(Capsule().fill(Brand.Palette.goldLight))
                                    .overlay(Capsule().strokeBorder(Brand.Palette.amber.opacity(0.8), lineWidth: 1.2))
                                }
                                .buttonStyle(SquishButtonStyle())
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
    }
}
