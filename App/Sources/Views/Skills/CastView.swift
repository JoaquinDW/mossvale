import SwiftUI
import MossvaleEngine

/// The cast, on the dock at golden hour. A fish's shadow drifts out on the water. Hold to wind up: an aiming
/// ring sweeps out over the water and back. Let go when the ring is on the shadow (gold = perfect). The farmer
/// throws, the float flies out on its line, lands with a splash, the fish bites and leaps out; then the farmer
/// keeps fishing as usual. Everything is driven by time since the throw, so it's one TimelineView.
struct CastView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let trip: FishingTrip
    private var activity: ActivityDef { trip.activity }

    @State private var center = Double.random(in: 0.5...0.86)
    @State private var holdStart: Date?
    @State private var power: Double?
    @State private var releasedAt: Date?
    @State private var quality: CastQuality?
    @State private var showResult = false

    // Beats after the throw (seconds).
    private let flight = 0.75, bite = 1.0, reel = 0.7, jump = 0.95
    private var jumpAt: Double { flight + bite + reel }

    var body: some View {
        let target = store.engine.castTarget(activity)
        GeometryReader { g in
            TimelineView(.animation) { ctx in
                scene(g.size, now: ctx.date, target: target)
            }
            .overlay(alignment: .top) { header }
            .overlay(alignment: .bottom) {
                if showResult { result.padding(.horizontal, 18).padding(.bottom, 18).transition(.move(edge: .bottom).combined(with: .opacity)) }
            }
        }
        .background { ArtImage(name: "scene_fishing", fallback: .tile, contentMode: .fill).ignoresSafeArea() }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard holdStart == nil, power == nil else { return }
                    holdStart = .now
                    store.feedback.play(.tap)
                }
                .onEnded { _ in release(target) }
        )
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: L("cast.button")) { holdStart = .now.addingTimeInterval(-target.period * center); release(target) }
        .statusBarHidden()
    }

    // MARK: Scene

    @ViewBuilder private func scene(_ size: CGSize, now: Date, target: (good: Double, perfect: Double, period: Double)) -> some View {
        let W = size.width, H = size.height
        let e = releasedAt.map { now.timeIntervalSince($0) } ?? -1
        let aiming = power == nil
        let aim = holdStart.map { pingPong(now.timeIntervalSince($0) / target.period) }
        let pose = poseName(e: e, holding: holdStart != nil && aiming)
        let angler = anglerFrame(W, H)
        let tip = rodTip(pose, angler)
        let landing = water(power ?? center, W, H)

        ZStack(alignment: .topLeading) {
            // The fish: a shadow that drifts, then swims to the float once it's in the water.
            if e < jumpAt {
                let base = water(center, W, H)
                let wander = CGPoint(x: sin(now.timeIntervalSinceReferenceDate * 0.9) * 16 * base.scale,
                                     y: cos(now.timeIntervalSinceReferenceDate * 0.7) * 5 * base.scale)
                let toFloat = e > flight ? min(1, (e - flight) / bite) : 0
                let p = CGPoint(x: lerp(base.point.x + wander.x, landing.point.x, toFloat), y: lerp(base.point.y + wander.y, landing.point.y + 6, toFloat))
                let w = (70 + 380 * target.good) * base.scale
                ArtImage(name: "fx_fish_shadow")
                    .frame(width: w, height: w * 0.62)
                    .rotationEffect(.degrees(-20 + sin(now.timeIntervalSinceReferenceDate * 1.3) * 8))
                    .opacity(0.95)
                    .shadow(color: .black.opacity(0.35), radius: 4)
                    .position(p)
                if aiming {
                    ArtImage(name: "fx_gold_ring")
                        .frame(width: (90 + 700 * target.good) * base.scale, height: (32 + 250 * target.good) * base.scale)
                        .opacity(0.6 + 0.3 * sin(now.timeIntervalSinceReferenceDate * 3))
                        .shadow(color: Brand.Palette.goldLight.opacity(0.8), radius: 6)
                        .position(base.point)
                }
            }

            // The aiming ring sweeping across the water while the player holds.
            if let a = aim, aiming {
                let at = water(a, W, H)
                let d = abs(a - center)
                let ring = d <= target.perfect ? "fx_gold_ring" : "fx_ripple"
                ArtImage(name: ring)
                    .frame(width: 150 * at.scale, height: 52 * at.scale)
                    .scaleEffect(d <= target.good ? 1.15 : 0.9)
                    .opacity(d <= target.good ? 1 : 0.55)
                    .shadow(color: d <= target.perfect ? Brand.Palette.goldLight : .clear, radius: 10)
                    .position(at.point)
            }

            // Splash and ripples where the float lands.
            if e >= flight {
                ForEach(0..<3, id: \.self) { i in
                    let r = (e - flight - Double(i) * 0.28) / 1.5
                    if r > 0 && r < 1 {
                        ArtImage(name: "fx_ripple")
                            .frame(width: 140 * landing.scale, height: 46 * landing.scale)
                            .scaleEffect(0.3 + 1.5 * r)
                            .opacity(1 - r)
                            .position(x: landing.point.x, y: landing.point.y + 4)
                    }
                }
                let s = (e - flight) / 0.55
                if s < 1 {
                    ArtImage(name: "fx_splash")
                        .frame(width: 110 * landing.scale, height: 110 * landing.scale)
                        .scaleEffect(0.4 + 0.8 * s, anchor: .bottom)
                        .opacity(1 - s)
                        .position(x: landing.point.x, y: landing.point.y - 34 * landing.scale)
                }
            }

            // Line and float.
            if !aiming, e < jumpAt + 0.2 {
                let float = floatPoint(e: e, from: tip, to: landing.point, H: H)
                Path { p in
                    p.move(to: tip)
                    // A soft belly: slack once the float is down, nearly straight while it flies.
                    let sag: CGFloat = e < flight ? 14 : 46
                    p.addQuadCurve(to: float, control: CGPoint(x: (tip.x + float.x) / 2 + sag * 0.9, y: (tip.y + float.y) / 2 + sag))
                }
                .stroke(Color.white.opacity(0.8), lineWidth: 1.2)
                ArtImage(name: "fx_bobber")
                    .frame(width: floatSize(e: e, scale: landing.scale), height: floatSize(e: e, scale: landing.scale))
                    .position(float)
            }

            // The farmer on the dock.
            ArtImage(name: "angler_\(pose)")
                .frame(width: angler.width, height: angler.height)
                .position(x: angler.midX, y: angler.midY)
                .shadow(color: .black.opacity(0.35), radius: 6, y: 4)

            // The catch leaps out of the water toward the dock.
            if e >= jumpAt, e < jumpAt + jump + 0.6, let q = quality {
                let j = min(1, (e - jumpAt) / jump)
                let from = landing.point, to = CGPoint(x: W * 0.62, y: H * 0.74)
                let p = CGPoint(x: lerp(from.x, to.x, j), y: lerp(from.y, to.y, j) - sin(.pi * j) * H * 0.22)
                ItemIcon(item: store.content.itemByID[activity.primaryOutput], size: 44 + 70 * j)
                    .rotationEffect(.degrees(-30 + 360 * j))
                    .shadow(color: q == .perfect ? Brand.Palette.goldLight : .black.opacity(0.4), radius: q == .perfect ? 14 : 4)
                    .position(p)
                if j < 0.5 {
                    ArtImage(name: "fx_droplets").frame(width: 120, height: 120).opacity(1 - j * 2)
                        .position(x: from.x + 30, y: from.y - 50)
                }
                if q == .perfect {
                    ArtImage(name: "fx_sparkles").frame(width: 200, height: 200)
                        .scaleEffect(0.6 + j * 0.6).opacity(j < 0.85 ? 1 : (1 - j) / 0.15 + 0.2)
                        .position(p)
                }
            }
        }
        .frame(width: W, height: H)
    }

    private var header: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                ItemIcon(item: store.content.itemByID[activity.primaryOutput], size: 40)
                Text(store.t(activity.name)).font(Brand.Typeface.display(.title3)).foregroundStyle(Brand.Palette.creamText)
                Spacer(minLength: 6)
                if power == nil {
                    Button(L("cast.skip")) { store.finishCast(nil) }
                        .font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.creamText.opacity(0.9))
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Capsule().fill(.black.opacity(0.35)))
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Brand.Palette.woodDark.opacity(0.85)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Brand.Palette.gold.opacity(0.7), lineWidth: 1.5))
            if power == nil {
                Text(L(holdStart == nil ? "cast.hint" : "cast.hint.release"))
                    .font(.subheadline.weight(.bold)).foregroundStyle(Brand.Palette.creamText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(Capsule().fill(.black.opacity(0.4)))
                    .transition(.opacity)
                if !trip.hasCastBonus {
                    Text(L("cast.bonus.cooling"))
                        .font(.footnote.weight(.semibold)).foregroundStyle(Brand.Palette.creamText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(Capsule().fill(Brand.Palette.woodDark.opacity(0.85)))
                }
            }
        }
        .padding(.horizontal, 16).padding(.top, 8)
        .animation(.easeOut(duration: 0.2), value: holdStart)
    }

    private var result: some View {
        let q = quality
        let title = q.map { "cast.result.\(["weak", "good", "perfect"][$0.rawValue])" } ?? "cast.result.ready"
        return VStack(spacing: 8) {
            Text(L(title))
                .font(Brand.Typeface.display(.title2)).foregroundStyle(q == .perfect ? Brand.Palette.goldLight : Brand.Palette.creamText)
            if let q, let state = store.state {
                let qty = store.engine.castYield(activity, q, state)
                HStack(spacing: 8) {
                    Text("+\(qty)").font(Brand.Typeface.number(.title2)).foregroundStyle(Brand.Palette.creamText)
                    ItemIcon(item: store.content.itemByID[activity.primaryOutput], size: 40)
                    Text(store.itemName(activity.primaryOutput)).font(.headline).foregroundStyle(Brand.Palette.creamText)
                }
            }
            Text(L("cast.then", formatDuration(trip.length))).font(.footnote)
                .foregroundStyle(Brand.Palette.creamText).multilineTextAlignment(.center)
            Button { store.finishCast(q) } label: { Text(L("cast.go")).frame(maxWidth: .infinity) }
                .buttonStyle(PrimaryButtonStyle(color: Brand.Palette.moss))
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Brand.Palette.woodDark.opacity(0.88)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(q == .perfect ? Brand.Palette.goldLight : Brand.Palette.gold.opacity(0.7), lineWidth: q == .perfect ? 2.5 : 1.5))
    }

    // MARK: Geometry

    /// Where the farmer stands: on the dock, a third of the screen tall, rod hand right of centre.
    private func anglerFrame(_ W: CGFloat, _ H: CGFloat) -> CGRect {
        let h = H * 0.36, w = h * 743 / 954
        return CGRect(x: W * 0.40 - w * 0.32, y: H * 0.985 - h, width: w, height: h)
    }

    /// The rod tip of each pose, as a share of the sprite (measured on the sliced art).
    private func rodTip(_ pose: String, _ f: CGRect) -> CGPoint {
        let t: (Double, Double) = ["ready": (0.849, 0.048), "windup": (0.132, 0.056), "throw": (0.976, 0.005), "reel": (0.752, 0.004)][pose] ?? (0.85, 0.05)
        return CGPoint(x: f.minX + f.width * t.0, y: f.minY + f.height * t.1)
    }

    /// A spot on the water `d` of the way out (0 = by the dock, 1 = far bank), with its perspective scale.
    private func water(_ d: Double, _ W: CGFloat, _ H: CGFloat) -> (point: CGPoint, scale: CGFloat) {
        (CGPoint(x: W * (0.56 + 0.1 * d), y: H * (0.70 - 0.40 * d)), CGFloat(1 - 0.55 * d))
    }

    private func floatPoint(e: Double, from: CGPoint, to: CGPoint, H: CGFloat) -> CGPoint {
        if e < flight {
            let u = e / flight
            return CGPoint(x: lerp(from.x, to.x, u), y: lerp(from.y, to.y, u) - sin(.pi * u) * H * 0.16)
        }
        let t = e - flight
        let dip: CGFloat = (t > bite && t < bite + reel) ? 7 : 0
        return CGPoint(x: to.x, y: to.y + sin(t * 5) * 2 + dip)
    }

    private func floatSize(e: Double, scale: CGFloat) -> CGFloat {
        let end = 30 * scale + 6
        return e < flight ? lerp(30, end, e / flight) : end
    }

    private func poseName(e: Double, holding: Bool) -> String {
        if e < 0 { return holding ? "windup" : "ready" }
        if e < 0.35 { return "throw" }
        if e >= flight + bite && e < jumpAt + jump { return "reel" }
        return "ready"
    }

    private func pingPong(_ t: Double) -> Double {
        let f = t.truncatingRemainder(dividingBy: 2)
        return f < 1 ? f : 2 - f
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: Double) -> CGFloat { a + (b - a) * CGFloat(t) }

    // MARK: The throw

    private func release(_ target: (good: Double, perfect: Double, period: Double)) {
        guard let start = holdStart, power == nil else { return }
        let p = pingPong(Date.now.timeIntervalSince(start) / target.period)
        let q = trip.hasCastBonus ? store.engine.castQuality(distance: abs(p - center), activity) : nil
        power = p
        quality = q
        releasedAt = .now
        store.feedback.play(.cast)
        if reduceMotion {
            withAnimation { showResult = true }
            return
        }
        after(flight) { store.feedback.play(.plop) }
        guard let q else {
            after(flight + 0.55) { withAnimation(.easeOut(duration: 0.25)) { showResult = true } }
            return
        }
        after(flight + bite) { store.feedback.play(.reel) }
        after(jumpAt) { store.feedback.play(.catchFish) }
        if q == .perfect { after(jumpAt + 0.5) { store.feedback.play(.perfect) } }
        after(jumpAt + jump + 0.15) { withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { showResult = true } }
    }

    private func after(_ s: Double, _ f: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: f)
    }
}
