import SwiftUI
import MossvaleEngine

/// A tiny living scene for the current action: the skill's painted spot, the farmer working in front of it,
/// and an effect per skill (chips, sparks, steam, a float and a leaping fish, a crop that grows).
/// Everything is a pure function of the clock and the action's start, so it never drifts from the engine:
/// the farmer's swings split each action evenly and the last one lands when the item arrives.
/// Every completed action also pops a "+N". Reduce Motion shows a still frame.
struct ActionAnimator: View {
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let activity: ActivityDef
    let start: Date
    let duration: Double
    let completed: Int
    /// 0 = the farmer (has a pose per skill), 1 = the helper (idle sprite with a bob).
    var slot: Int = 0
    var size: CGFloat = 84

    @State private var pops: [Pop] = []
    @State private var lastCompleted: Int?

    struct Pop: Identifiable { let id = UUID(); var lifted = false }

    private var skill: String { activity.skill }
    private var product: ItemDef? { store.activityIcon(activity) }
    private var spot: CGPoint { Self.spots[skill] ?? CGPoint(x: 0.4, y: 0.5) }

    /// Where the work happens inside each `vignette_<skill>` painting (unit coordinates of the square).
    static let spots: [String: CGPoint] = [
        "farming": CGPoint(x: 0.42, y: 0.56), "fishing": CGPoint(x: 0.24, y: 0.64),
        "foraging": CGPoint(x: 0.32, y: 0.44), "woodcutting": CGPoint(x: 0.39, y: 0.43),
        "mining": CGPoint(x: 0.40, y: 0.44), "cooking": CGPoint(x: 0.375, y: 0.40),
        "crafting": CGPoint(x: 0.33, y: 0.37), "husbandry": CGPoint(x: 0.36, y: 0.60),
    ]

    var body: some View {
        Group {
            if reduceMotion {
                scene(at: start.addingTimeInterval(duration * 0.5))
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { ctx in scene(at: ctx.date) }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .onAppear { lastCompleted = completed }
        .onChange(of: completed) { old, new in
            guard new > (lastCompleted ?? old) else { lastCompleted = new; return }
            lastCompleted = new
            celebrate()
        }
    }

    // MARK: - Scene

    @ViewBuilder
    private func scene(at now: Date) -> some View {
        let t = now.timeIntervalSinceReferenceDate
        let p = progress(at: now)
        let strike = strikePhase(p)
        ZStack {
            // painted spot, cropped to a framed circle
            ZStack {
                ArtImage(name: "vignette_\(skill)", fallback: .tile, contentMode: .fill)
                effects(p: p, strike: strike, t: t)
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(LinearGradient(colors: [Brand.Palette.goldLight, Brand.Palette.woodLight], startPoint: .top, endPoint: .bottom), lineWidth: 3))
            .shadow(color: .black.opacity(0.25), radius: 2, y: 1)

            worker(strike: strike, t: t)

            // floating "+N"
            ForEach(pops) { pop in
                HStack(spacing: 2) {
                    Text("+\(activity.outputs.first?.qty ?? 1)").font(Brand.Typeface.number(.subheadline)).foregroundStyle(Brand.Palette.moss)
                    ItemIcon(item: product, size: 16)
                }
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Capsule().fill(Brand.Palette.card).shadow(radius: 1))
                .offset(x: -size * 0.1, y: pop.lifted ? -size * 0.66 : -size * 0.22)
                .opacity(pop.lifted ? 0 : 1)
            }
        }
    }

    /// The farmer in front of the frame, feet on its lower-right edge. Swings tilt him around the feet.
    @ViewBuilder
    private func worker(strike: Double, t: Double) -> some View {
        let h = size * 0.86
        let w = h * 483 / 656
        if slot == 0 {
            ArtImage(name: "pose_\(skill)", fallback: .symbol("figure.stand", Brand.Palette.wood))
                .frame(width: w, height: h)
                .rotationEffect(.degrees(swingAngle(strike)), anchor: .bottom)
                .shadow(color: .black.opacity(0.45), radius: 2, y: 1)
                .offset(x: size * 0.38, y: size * 0.12)
        } else {
            ArtImage(name: "char_helper_idle")
                .frame(width: h * 0.62, height: h)
                .scaleEffect(y: 1 + 0.02 * sin(t * 3.2), anchor: .bottom)
                .shadow(color: .black.opacity(0.45), radius: 2, y: 1)
                .offset(x: size * 0.4, y: size * 0.12)
        }
    }

    @ViewBuilder
    private func effects(p: Double, strike: Double, t: Double) -> some View {
        let at = CGSize(width: (spot.x - 0.5) * size, height: (spot.y - 0.5) * size)
        switch skill {
        case "fishing":
            fishing(p: p, t: t, at: at, sway: swingAngle(strike))
        case "cooking":
            steam(t: t, at: at)
        case "woodcutting":
            chips(strike: strike, at: at, colors: [Color(hex: 0xC8954F), Color(hex: 0x8A5A2B), Color(hex: 0xE3C08A)], gravity: true)
        case "mining":
            chips(strike: strike, at: at, colors: [Color(hex: 0x9A958C), Color(hex: 0xC47A3A), Color(hex: 0x6E6A64)], gravity: true)
        case "crafting":
            chips(strike: strike, at: at, colors: [Color(hex: 0xFFE08A), Color(hex: 0xFFB347), .white], gravity: false)
        default: // farming, foraging, husbandry: the product grows over the action
            grow(p: p, at: at)
        }
    }

    // MARK: - Effects

    /// The crop (or berry, egg, milk...) rises out of the spot as the action fills up.
    private func grow(p: Double, at: CGSize) -> some View {
        let g = 0.35 + 0.65 * easeOut(p)
        let scale: CGFloat = skill == "husbandry" ? 0.2 : (skill == "foraging" ? 0.26 : 0.34)  // eggs stay hen-sized
        return ItemIcon(item: product, size: size * scale)
            .scaleEffect(g, anchor: .bottom)
            .offset(x: at.width, y: at.height - size * 0.08)
            .shadow(color: .black.opacity(0.3), radius: 1, y: 1)
    }

    /// A float bobbing on the water; near the end of each action the fish leaps and splashes back.
    @ViewBuilder
    private func fishing(p: Double, t: Double, at: CGSize, sway: Double) -> some View {
        let bob = sin(t * 2 * .pi / 1.6) * size * 0.012
        let leap = p > 0.82 ? (p - 0.82) / 0.18 : 0
        let splash = p < 0.14 ? p / 0.14 : (leap > 0.95 ? 0.01 : 0)
        let floatY = at.height + bob - (leap > 0 ? size * 0.04 * sin(leap * .pi) : 0)
        ZStack {
            // the line, from the rod tip in the farmer's pose down to the float
            Path { path in
                path.move(to: rodTip(sway: sway))
                path.addQuadCurve(to: CGPoint(x: size * 0.5 + at.width, y: size * 0.5 + floatY - size * 0.03),
                                  control: CGPoint(x: size * 0.42, y: size * 0.56))
            }
            .stroke(Color.white.opacity(0.7), lineWidth: 0.7)
            .frame(width: size, height: size)
            // ripples under the float
            Ellipse().stroke(Color.white.opacity(0.55 * (1 - fmod(t / 1.6, 1))), lineWidth: 1)
                .frame(width: size * (0.08 + 0.12 * fmod(t / 1.6, 1)), height: size * (0.03 + 0.04 * fmod(t / 1.6, 1)))
                .offset(x: at.width, y: at.height + size * 0.02)
            // the float
            ZStack(alignment: .top) {
                Capsule().fill(.white).frame(width: size * 0.05, height: size * 0.07)
                Capsule().fill(Brand.Palette.terracotta).frame(width: size * 0.05, height: size * 0.035)
            }
            .offset(x: at.width, y: floatY)
            // the catch
            if leap > 0 {
                ItemIcon(item: product, size: size * 0.3)
                    .rotationEffect(.degrees(-50 + 100 * leap))
                    .offset(x: at.width + size * 0.08 * (leap - 0.5), y: at.height - size * 0.26 * sin(leap * .pi))
            }
            if splash > 0 {
                ForEach(0..<6, id: \.self) { i in
                    let a = Double(i) / 5 * .pi
                    Circle().fill(Color.white.opacity(0.9 * (1 - splash)))
                        .frame(width: size * 0.035, height: size * 0.035)
                        .offset(x: at.width + cos(a) * size * 0.14 * splash,
                                y: at.height - sin(a) * size * 0.12 * splash + size * 0.1 * splash * splash)
                }
            }
        }
    }

    /// Tip of the rod in `pose_fishing` (unit (0.57, 0.29) of the vignette when upright), turned with the farmer's
    /// sway around his feet so the line stays attached to the rod.
    private func rodTip(sway: Double) -> CGPoint {
        let pivot = CGPoint(x: size * 0.88, y: size * 1.05)          // feet: worker offset + half his height
        let dx = size * 0.57 - pivot.x, dy = size * 0.29 - pivot.y
        let r = sway * .pi / 180
        return CGPoint(x: pivot.x + dx * cos(r) - dy * sin(r), y: pivot.y + dx * sin(r) + dy * cos(r))
    }

    /// Soft puffs rising from the pot, staggered so there is always one in the air.
    private func steam(t: Double, at: CGSize) -> some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                let f = fmod(t / 2.4 + Double(i) / 3, 1)
                Circle().fill(Color.white.opacity(0.55 * (1 - f)))
                    .frame(width: size * (0.07 + 0.1 * f), height: size * (0.07 + 0.1 * f))
                    .blur(radius: 1.5)
                    .offset(x: at.width + sin(f * 5 + Double(i)) * size * 0.04, y: at.height - size * 0.32 * f)
            }
        }
    }

    /// A burst at the moment the tool lands: wood or rock chips that fall, or sparks that fade upward.
    @ViewBuilder
    private func chips(strike: Double, at: CGSize, colors: [Color], gravity: Bool) -> some View {
        let since = strike >= 0.62 ? (strike - 0.62) / 0.38 : -1
        if since >= 0 {
            ZStack {
                ForEach(0..<7, id: \.self) { (i: Int) in
                    let o: CGSize = chipOffset(i, since: since, gravity: gravity)
                    Chip(color: colors[i % colors.count], width: size * (gravity ? 0.06 : 0.035), height: size * (gravity ? 0.04 : 0.035),
                         angle: Double(i) * 50 + since * 300, opacity: 1 - since)
                        .offset(x: at.width + o.width, y: at.height + o.height)
                }
            }
        }
    }

    /// Chip `i` flies mostly upward, spread left to right; with gravity it then falls.
    private func chipOffset(_ i: Int, since: Double, gravity: Bool) -> CGSize {
        let a: Double = (0.15 + Double(i) / 6 * 0.7) * .pi
        let spread: Double = Double((i * 37) % 5) / 4
        let v: Double = Double(size) * (0.16 + 0.05 * spread)
        let fall: Double = gravity ? Double(size) * 0.35 * since * since : 0
        return CGSize(width: -cos(a) * v * since, height: -sin(a) * v * since + fall)
    }

    // MARK: - Timing

    /// Progress of the current action, 0..<1, wrapping every `duration`.
    private func progress(at now: Date) -> Double {
        let d = max(0.1, duration)
        let e = now.timeIntervalSince(start)
        return fmod(fmod(e, d) + d, d) / d
    }

    /// Phase inside the current swing. Swings split each action evenly (about one per 1.2 s).
    private func strikePhase(_ p: Double) -> Double { Self.strikePhase(p, duration: duration) }

    static func strikePhase(_ p: Double, duration: Double) -> Double {
        let n = max(1, (duration / 1.2).rounded())
        return fmod(p * n, 1)
    }

    /// Wind up slowly, strike fast, settle back.
    private func swingAngle(_ q: Double) -> Double { Self.swingAngle(q, skill: skill) }

    static func swingAngle(_ q: Double, skill: String) -> Double {
        func easeOut(_ x: Double) -> Double { 1 - pow(1 - min(max(x, 0), 1), 2) }
        switch skill {
        case "fishing", "cooking": return 2.5 * sin(q * 2 * .pi)      // gentle sway
        default: break
        }
        // He faces left, so leaning back (wind-up) is clockwise and the strike swings him counter-clockwise.
        if q < 0.55 { return 5 * easeOut(q / 0.55) }                      // wind-up, lean back
        if q < 0.62 { return 5 - 14 * ((q - 0.55) / 0.07) }               // strike, lean into it
        return -9 * (1 - easeOut((q - 0.62) / 0.38))                      // recover
    }

    private func easeOut(_ x: Double) -> Double { 1 - pow(1 - min(max(x, 0), 1), 2) }

    private func celebrate() {
        let pop = Pop()
        pops.append(pop)
        if pops.count > 3 { pops.removeFirst() }
        if reduceMotion {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { pops.removeAll { $0.id == pop.id } }
            return
        }
        withAnimation(.easeOut(duration: 0.9)) {
            if let i = pops.firstIndex(where: { $0.id == pop.id }) { pops[i].lifted = true }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { pops.removeAll { $0.id == pop.id } }
    }
}

/// One wood chip, rock chip or spark.
private struct Chip: View {
    let color: Color
    let width: CGFloat
    let height: CGFloat
    let angle: Double
    let opacity: Double
    var body: some View {
        RoundedRectangle(cornerRadius: 1.5).fill(color)
            .overlay(RoundedRectangle(cornerRadius: 1.5).stroke(Color.black.opacity(0.3), lineWidth: 0.5))
            .frame(width: width, height: height)
            .rotationEffect(.degrees(angle))
            .opacity(opacity)
    }
}
