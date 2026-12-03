import SwiftUI

// A few short guided tours: the screen dims, the part being explained stays lit inside a glowing frame, and
// Tomás explains it in a speech card with Back / Next. Each tour runs once (remembered on the device) and can
// be skipped with the cross. Debug: launch with `-MVResetTours 1` to see them all again.

/// One stop on a tour: what to light up (a `coachTarget` id, or nothing for a centred card) and what to say.
struct CoachStep {
    let target: String?
    let key: String
    var speaker = "tomas"
}

enum Tour: String, CaseIterable {
    /// First minutes of a new game, on the guided farm.
    case intro
    /// The farm once the guide is done: spaces, side icons, pantry, farmer, next building.
    case farm
    /// First visit to Crafts.
    case skills
    /// First visit to Villagers.
    case villagers

    var steps: [CoachStep] {
        switch self {
        case .intro:
            return [CoachStep(target: nil, key: "intro.welcome"),
                    CoachStep(target: "guide", key: "intro.guide"),
                    CoachStep(target: "garden", key: "intro.garden"),
                    CoachStep(target: "worker", key: "intro.worker"),
                    CoachStep(target: "valley", key: "intro.valley"),
                    CoachStep(target: "tabs", key: "intro.tabs")]
        case .farm:
            return [CoachStep(target: "spaces", key: "farm.spaces"),
                    CoachStep(target: "rails", key: "farm.rails"),
                    CoachStep(target: "pantry", key: "farm.pantry"),
                    CoachStep(target: "workerStrip", key: "farm.worker"),
                    CoachStep(target: "nextBuilding", key: "farm.next")]
        case .skills:
            return [CoachStep(target: "skill.first", key: "skills.list"),
                    CoachStep(target: "workshop", key: "skills.workshop")]
        case .villagers:
            return [CoachStep(target: "villager.first", key: "villagers.card")]
        }
    }
}

@Observable
final class Coach {
    /// Where each target sits on screen (global coordinates), reported by `coachTarget`.
    var frames: [String: CGRect] = [:]
    private(set) var tour: Tour?
    private(set) var step = 0

    @ObservationIgnored private let key = "mv.tours.done"

    init() {
        if ProcessInfo.processInfo.arguments.contains("-MVResetTours") { UserDefaults.standard.removeObject(forKey: key) }
    }

    var current: CoachStep? { tour.flatMap { $0.steps[safe: step] } }
    var currentTarget: String? { current?.target }

    func hasSeen(_ t: Tour) -> Bool { (UserDefaults.standard.stringArray(forKey: key) ?? []).contains(t.rawValue) }

    /// Starts a tour unless it has been seen or another is running. Waits a beat so the screen settles first.
    func start(_ t: Tour, after delay: Double = 0.7) {
        guard tour == nil, !hasSeen(t) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [self] in
            guard tour == nil, !hasSeen(t) else { return }
            withAnimation(.easeOut(duration: 0.3)) { tour = t; step = 0 }
        }
    }

    func next() {
        guard let t = tour else { return }
        if step + 1 < t.steps.count {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { step += 1 }
        } else {
            finish()
        }
    }

    func back() {
        guard step > 0 else { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { step -= 1 }
    }

    /// Done or skipped: either way, this tour won't show again.
    func finish() {
        guard let t = tour else { return }
        var seen = UserDefaults.standard.stringArray(forKey: key) ?? []
        if !seen.contains(t.rawValue) { seen.append(t.rawValue) }
        UserDefaults.standard.set(seen, forKey: key)
        withAnimation(.easeOut(duration: 0.25)) { tour = nil; step = 0 }
    }
}

private extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

// MARK: - Marking targets

private struct CoachTarget: ViewModifier {
    @Environment(GameStore.self) private var store
    let id: String
    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { store.coach.frames[id] = $0 }
            .id("coach.\(id)")
    }
}

extension View {
    /// Lets a tour light this view up (and scroll to it, inside a `ScrollViewReader`).
    func coachTarget(_ id: String) -> some View { modifier(CoachTarget(id: id)) }
}

// MARK: - The overlay

/// The dimmed screen with a rounded hole over the target. Drawn with even-odd fill so only the hole is clear.
private struct Spotlight: Shape {
    var hole: CGRect
    var corner: CGFloat = 20

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(.init(hole.origin.x, hole.origin.y), .init(hole.size.width, hole.size.height)) }
        set { hole = CGRect(x: newValue.first.first, y: newValue.first.second, width: newValue.second.first, height: newValue.second.second) }
    }

    func path(in rect: CGRect) -> Path {
        var p = Path(rect)
        if hole.width > 1 { p.addRoundedRect(in: hole, cornerSize: CGSize(width: corner, height: corner), style: .continuous) }
        return p
    }
}

struct CoachOverlay: View {
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glow = false

    var body: some View {
        let coach = store.coach
        if let tour = coach.tour, let step = coach.current {
            GeometryReader { g in
                let origin = g.frame(in: .global).origin
                let hole = step.target.flatMap { coach.frames[$0] }
                    .map { $0.offsetBy(dx: -origin.x, dy: -origin.y).insetBy(dx: -8, dy: -8) }
                    .map { $0.intersection(CGRect(origin: .zero, size: g.size).insetBy(dx: 4, dy: 4)) }
                ZStack(alignment: .topLeading) {
                    Spotlight(hole: hole ?? CGRect(x: g.size.width / 2, y: g.size.height / 2, width: 0, height: 0))
                        .fill(Color.black.opacity(0.6), style: FillStyle(eoFill: true))
                        .contentShape(Rectangle())
                        .onTapGesture { }   // the tour holds the screen until Next, Back or the cross
                    if let hole {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Brand.Palette.goldLight, lineWidth: 3)
                            .shadow(color: Brand.Palette.goldLight.opacity(glow ? 0.9 : 0.3), radius: glow ? 14 : 4)
                            .scaleEffect(glow && !reduceMotion ? 1.015 : 1)
                            .frame(width: hole.width, height: hole.height)
                            .offset(x: hole.minX, y: hole.minY)
                            .allowsHitTesting(false)
                    }
                    card(tour: tour, step: step, hole: hole, size: g.size, safe: g.safeAreaInsets)
                }
                .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.82), value: hole)
            }
            .ignoresSafeArea()
            .transition(.opacity)
            .onAppear {
                guard !reduceMotion else { glow = true; return }
                withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) { glow = true }
            }
        }
    }

    /// Above the lit area when it sits low on screen, below it when it sits high, centred when nothing is lit.
    @ViewBuilder private func card(tour: Tour, step: CoachStep, hole: CGRect?, size: CGSize, safe: EdgeInsets) -> some View {
        let width = min(size.width - 28, 440)
        let x = (size.width - width) / 2
        let top = max(safe.top, 50) + 8
        let bottom = size.height - max(safe.bottom, 20) - 8
        let card = CoachCard(tour: tour, index: store.coach.step, step: step,
                             pointer: hole.map { h in (h.midY > size.height / 2 ? Edge.bottom : .top, h.midX - x) },
                             width: width)
            .id("\(tour.rawValue).\(store.coach.step)")
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .scale(scale: 0.88, anchor: .center).combined(with: .opacity),
                                                               removal: .opacity))
        if let hole {
            let above = hole.minY - top, below = bottom - hole.maxY
            if max(above, below) < 230 {
                // Not enough room either side: sit at the bottom, over the lit area's lower edge.
                card.frame(width: width).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, size.height - bottom + 90).offset(x: x)
            } else if hole.midY > size.height / 2 {
                card.frame(width: width).frame(height: hole.minY - 14 - top, alignment: .bottom).offset(x: x, y: top)
            } else {
                card.frame(width: width).frame(maxHeight: .infinity, alignment: .top).padding(.top, hole.maxY + 14).offset(x: x)
            }
        } else {
            card.frame(width: width).frame(maxWidth: .infinity, maxHeight: .infinity).offset(x: 0)
        }
    }
}

/// The speech card: who's talking, a title and a line, the dots, Back and Next (Done on the last stop).
private struct CoachCard: View {
    @Environment(GameStore.self) private var store
    let tour: Tour
    let index: Int
    let step: CoachStep
    /// Which edge the little pointer sits on, and how far along it (in the card's coordinates).
    let pointer: (Edge, CGFloat)?
    let width: CGFloat

    var body: some View {
        let count = tour.steps.count
        let last = index == count - 1
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ArtImage(name: "villager_\(step.speaker)", contentMode: .fill)
                    .frame(width: 60, height: 60).clipShape(Circle())
                    .overlay(Circle().strokeBorder(Brand.Palette.gold, lineWidth: 2))
                    .background(Circle().fill(Brand.Palette.paper))
                    .bob(2.5, period: 2.4)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.villagerName(step.speaker).uppercased())
                        .font(.caption.weight(.heavy)).tracking(1.2).foregroundStyle(Brand.Palette.terracotta)
                    Text(L("tour.\(step.key).title")).font(Brand.Typeface.title(.title3)).foregroundStyle(Brand.Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L("tour.\(step.key).body")).font(.subheadline).foregroundStyle(Brand.Palette.ink.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button { store.coach.finish(); store.feedback.play(.tap) } label: {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .heavy)).foregroundStyle(Brand.Palette.inkSoft)
                        .frame(width: 30, height: 30).background(Circle().fill(Brand.Palette.paperDeep.opacity(0.6)))
                }
                .buttonStyle(SquishButtonStyle())
                .accessibilityLabel(L("tour.skip"))
            }
            HStack(spacing: 10) {
                if count > 1 {
                    HStack(spacing: 5) {
                        ForEach(0..<count, id: \.self) { i in
                            Capsule().fill(i == index ? Brand.Palette.terracotta : Brand.Palette.line.opacity(0.45))
                                .frame(width: i == index ? 18 : 7, height: 7)
                        }
                    }
                    .animation(.spring(response: 0.35, dampingFraction: 0.7), value: index)
                    .accessibilityElement()
                    .accessibilityLabel(L("tour.progress", index + 1, count))
                }
                Spacer(minLength: 0)
                if index > 0 {
                    Button(L("tour.back")) { store.coach.back(); store.feedback.play(.tap) }
                        .font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.ink)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Capsule().strokeBorder(Brand.Palette.line, lineWidth: 1.5))
                        .buttonStyle(SquishButtonStyle())
                }
                Button(last ? L("tour.done") : L("tour.next")) { store.coach.next(); store.feedback.play(.tap) }
                    .font(.subheadline.weight(.heavy)).foregroundStyle(Brand.Palette.creamText)
                    .padding(.horizontal, 20).padding(.vertical, 10)
                    .background(Capsule().fill(LinearGradient(colors: [Brand.Palette.terracotta.opacity(0.9), Color(hex: 0x8E3F2C)], startPoint: .top, endPoint: .bottom)))
                    .overlay(Capsule().strokeBorder(Color(hex: 0x6E2E20).opacity(0.5), lineWidth: 1))
                    .shadow(color: Color(hex: 0x6E2E20).opacity(0.35), radius: 0, y: 2)
                    .buttonStyle(SquishButtonStyle())
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color(hex: 0xFFFBF3))
                .shadow(color: .black.opacity(0.3), radius: 18, y: 8)
        )
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Brand.Palette.goldLight.opacity(0.9), lineWidth: 1.5))
        .overlay(alignment: pointer?.0 == .bottom ? .bottomLeading : .topLeading) {
            if let pointer {
                let (edge, at) = pointer
                Triangle()
                    .fill(Color(hex: 0xFFFBF3))
                    .frame(width: 22, height: 12)
                    .rotationEffect(.degrees(edge == .bottom ? 180 : 0))
                    .offset(x: min(max(at, 30), width - 30) - 11, y: edge == .bottom ? 11 : -11)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}

private struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}
