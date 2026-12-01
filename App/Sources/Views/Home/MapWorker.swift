import SwiftUI
import MossvaleEngine

/// A worker on the valley board, easy to find at a glance: a pin over their head with the skill's icon and a
/// ring that fills with the current action, their working pose (swinging, swaying), a glowing ring at their
/// feet, and a little "+1" each time an action finishes. The farmer is gold, the helper is cream.
/// Tapping it opens that skill.
struct MapWorker: View {
    struct Placement {
        var slot: Int
        var cell: BoardDef.Cell
        var skill: String
        /// Horizontal position of the feet inside the tile, in tile widths.
        var x: CGFloat
        /// Sharing a tile with the other worker: the pins drop their names so they don't overlap.
        var shared = false
    }

    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let placement: Placement
    let tile: CGFloat
    let state: GameState
    @State private var pops: [Int] = []

    static func size(tile w: CGFloat) -> CGSize { CGSize(width: w * 0.62, height: w * 0.98) }

    /// Where each busy worker stands: the tile of their activity's zone, side by side when they share one.
    static func placements(_ s: GameState, cells: [BoardDef.Cell], store: GameStore) -> [Placement] {
        var out: [Placement] = []
        for i in s.slots.indices {
            guard let cur = store.engine.currentAction(slot: i, s),
                  let cell = cells.first(where: { if case .zone(let z) = $0.kind { return z == cur.activity.zone }; return false })
            else { continue }
            out.append(Placement(slot: i, cell: cell, skill: cur.activity.skill, x: 0.5))
        }
        let byCell = Dictionary(grouping: out.indices, by: { out[$0].cell.cell })
        for (_, idx) in byCell where idx.count > 1 {
            for (k, i) in idx.enumerated() { out[i].x = k == 0 ? 0.3 : 0.7; out[i].shared = true }
        }
        return out
    }

    private var tint: Color { placement.slot == 0 ? Brand.Palette.goldLight : Brand.Palette.creamText }

    var body: some View {
        if let cur = store.engine.currentAction(slot: placement.slot, state) {
            let start = state.lastSimulatedAt.addingTimeInterval(-cur.elapsed)
            let completed = state.actionCounts[cur.activity.id] ?? 0
            Button {
                store.skillPath = [cur.activity.skill]
                store.tab = .skills
                store.feedback.play(.tap)
            } label: {
                TimelineView(.animation(minimumInterval: 1.0 / 24, paused: false)) { ctx in
                    scene(now: ctx.date, start: start, duration: cur.duration, item: store.activityIcon(cur.activity))
                }
            }
            .buttonStyle(.plain)
            .onChange(of: completed) { old, new in
                guard new > old else { return }
                let id = new
                pops.append(id)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { pops.removeAll { $0 == id } }
            }
            .accessibilityLabel(L("map.worker", placement.slot == 0 ? state.farmerName : L("home.helper"), store.t(cur.activity.name)))
            .accessibilityHint(L("home.pick"))
        }
    }

    private func scene(now: Date, start: Date, duration: Double, item: ItemDef?) -> some View {
        let d = max(0.1, duration)
        let e = now.timeIntervalSince(start)
        let p = fmod(fmod(e, d) + d, d) / d
        let t = now.timeIntervalSinceReferenceDate
        let motion = reduceMotion ? 0.0 : 1.0
        let pin = max(24, tile * 0.27)
        let bodyH = tile * 0.56
        return VStack(spacing: 2) {
            ZStack(alignment: .top) {
                pinView(progress: p, size: pin)
                    .offset(y: 2 * sin(t * 2.4) * motion)
                ForEach(pops, id: \.self) { id in
                    PopUp(item: item, size: max(14, tile * 0.14))
                        .id(id)
                }
            }
            ZStack(alignment: .bottom) {
                // glowing ring at the feet
                Ellipse()
                    .fill(RadialGradient(colors: [tint.opacity(0.75), tint.opacity(0)], center: .center, startRadius: 1, endRadius: tile * 0.2))
                    .frame(width: tile * 0.44, height: tile * 0.15)
                    .opacity(0.65 + 0.35 * sin(t * 3) * motion)
                    .offset(y: tile * 0.04)
                Ellipse()
                    .strokeBorder(tint, lineWidth: 1.5)
                    .frame(width: tile * 0.34, height: tile * 0.11)
                    .scaleEffect(1 + 0.08 * sin(t * 3) * motion)
                    .offset(y: tile * 0.035)
                figure(p: p, t: t * motion, height: bodyH)
            }
            .frame(height: bodyH)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .contentShape(Rectangle())
    }

    @ViewBuilder private func figure(p: Double, t: Double, height h: CGFloat) -> some View {
        if placement.slot == 0 {
            let q = ActionAnimator.strikePhase(p, duration: max(0.1, store.engine.currentAction(slot: 0, state)?.duration ?? 1.2))
            ArtImage(name: "pose_\(placement.skill)", fallback: .symbol("figure.stand", Brand.Palette.wood))
                .frame(width: h * 483 / 656, height: h)
                .rotationEffect(.degrees(reduceMotion ? 0 : ActionAnimator.swingAngle(q, skill: placement.skill)), anchor: .bottom)
                .modifier(Outline(color: tint))
        } else {
            ArtImage(name: "char_helper_idle")
                .frame(width: h * 0.62, height: h)
                .scaleEffect(y: 1 + 0.025 * sin(t * 3.2), anchor: .bottom)
                .modifier(Outline(color: tint))
        }
    }

    private func pinView(progress p: Double, size s: CGFloat) -> some View {
        let name = placement.slot == 0 ? state.farmerName : L("home.helper")
        return VStack(spacing: -1) {
            HStack(spacing: 4) {
                ring(progress: p, size: s)
                if !placement.shared {
                    Text(name)
                        .font(.system(size: max(10, s * 0.4), weight: .bold, design: .rounded))
                        .foregroundStyle(Brand.Palette.creamText)
                        .lineLimit(1).fixedSize()
                        .padding(.trailing, 7)
                }
            }
            .padding(2)
            .background(Capsule().fill(LinearGradient(colors: [Brand.Palette.woodLight, Brand.Palette.woodDark], startPoint: .top, endPoint: .bottom)))
            .overlay(Capsule().strokeBorder(tint, lineWidth: 1.5))
            Triangle().fill(tint).frame(width: s * 0.3, height: s * 0.2)
        }
        .fixedSize()
        .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
    }

    private func ring(progress p: Double, size s: CGFloat) -> some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Brand.Palette.woodLight, Brand.Palette.woodDark], startPoint: .top, endPoint: .bottom))
            Circle().stroke(Color.black.opacity(0.35), lineWidth: 3)
            Circle().trim(from: 0, to: p)
                .stroke(tint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            GameIcon(name: "skill_\(placement.skill)", fallback: "leaf.fill", size: s * 0.66, tint: Brand.Palette.creamText)
        }
        .frame(width: s, height: s)
    }
}

/// A thin light edge plus a dark drop shadow, so a painted figure stands out from a painted tile.
private struct Outline: ViewModifier {
    let color: Color
    func body(content: Content) -> some View {
        content
            .shadow(color: color.opacity(0.95), radius: 0.6)
            .shadow(color: color.opacity(0.7), radius: 1.2)
            .shadow(color: .black.opacity(0.55), radius: 2.5, y: 2)
    }
}

private struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.midX, y: r.maxY)); p.closeSubpath()
        }
    }
}

/// "+1" with the item, rising out of the pin and fading.
private struct PopUp: View {
    let item: ItemDef?
    let size: CGFloat
    @State private var up = false
    var body: some View {
        HStack(spacing: 2) {
            Text("+1").font(.system(size: size, weight: .heavy, design: .rounded)).foregroundStyle(Brand.Palette.creamText)
            if let item { ItemIcon(item: item, size: size * 1.2) }
        }
        .shadow(color: .black.opacity(0.7), radius: 1.5, y: 1)
        .offset(y: up ? -size * 2.6 : -size * 0.4)
        .opacity(up ? 0 : 1)
        .onAppear { withAnimation(.easeOut(duration: 1.0)) { up = true } }
        .allowsHitTesting(false)
    }
}
