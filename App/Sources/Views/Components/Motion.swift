import SwiftUI

// Small, reusable bits of motion that make the UI feel hand-made: things squash when pressed, cards arrive
// one after another, counters pop when they change, and anything waiting for you gives a little wiggle.
// Every effect is skipped when Reduce Motion is on.

/// Springy press for icon buttons: squashes down a touch and pops back with an overshoot.
struct SquishButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(x: configuration.isPressed ? 1.05 : 1, y: configuration.isPressed ? 0.9 : 1, anchor: .bottom)
            .animation(configuration.isPressed ? .easeOut(duration: 0.08) : .spring(response: 0.32, dampingFraction: 0.42),
                       value: configuration.isPressed)
    }
}

/// Cards that arrive one after another: each rises a little and settles with a soft spring.
private struct Cascade: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let index: Int
    @State private var shown = false

    func body(content: Content) -> some View {
        let on = shown || reduceMotion
        content
            .opacity(on ? 1 : 0)
            .offset(y: on ? 0 : 18)
            .scaleEffect(on ? 1 : 0.96, anchor: .top)
            .onAppear {
                guard !shown else { return }
                withAnimation(.spring(response: 0.48, dampingFraction: 0.72).delay(0.04 + Double(min(index, 10)) * 0.055)) { shown = true }
            }
    }
}

/// Overshoots and settles whenever `value` changes: coins landing, a badge ticking up.
private struct PopOnChange<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: V
    var scale: CGFloat = 1.28
    @State private var s: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .scaleEffect(s)
            .onChange(of: value) { _, _ in
                guard !reduceMotion else { return }
                s = scale
                withAnimation(.spring(response: 0.34, dampingFraction: 0.42)) { s = 1 }
            }
    }
}

/// Every few seconds, a quick shake that says "this wants you" (a badge, a ready harvest, a gift).
private struct Wiggle: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let active: Bool
    var period: Double = 3.2

    func body(content: Content) -> some View {
        if active && !reduceMotion {
            content.keyframeAnimator(initialValue: 0.0, repeating: true) { view, angle in
                view.rotationEffect(.degrees(angle), anchor: .bottom)
            } keyframes: { _ in
                LinearKeyframe(0, duration: period)
                CubicKeyframe(-9, duration: 0.08)
                CubicKeyframe(8, duration: 0.1)
                CubicKeyframe(-6, duration: 0.1)
                CubicKeyframe(4, duration: 0.1)
                CubicKeyframe(0, duration: 0.12)
            }
        } else {
            content
        }
    }
}

/// A slow, endless float up and down (something hovering, a tutorial pointer).
private struct Bob: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var amount: CGFloat = 4
    var period: Double = 1.6
    @State private var up = false

    func body(content: Content) -> some View {
        content
            .offset(y: reduceMotion ? 0 : (up ? -amount : amount))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: period / 2).repeatForever(autoreverses: true)) { up = true }
            }
    }
}

/// A glint of light that sweeps across a shape every few seconds (a button that's ready to press).
struct Shine<S: Shape>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let shape: S
    var active = true
    var period: Double = 3.4

    func body(content: Content) -> some View {
        content.overlay {
            if active && !reduceMotion {
                GeometryReader { g in
                    Color.clear.keyframeAnimator(initialValue: -0.6, repeating: true) { _, x in
                        LinearGradient(colors: [.white.opacity(0), .white.opacity(0.42), .white.opacity(0)], startPoint: .leading, endPoint: .trailing)
                            .frame(width: max(30, g.size.width * 0.28))
                            .rotationEffect(.degrees(18))
                            .offset(x: x * g.size.width)
                            .frame(width: g.size.width, height: g.size.height, alignment: .leading)
                    } keyframes: { _ in
                        LinearKeyframe(-0.6, duration: period)
                        CubicKeyframe(1.3, duration: 0.75)
                    }
                }
                .clipShape(shape)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }
}

extension View {
    /// Arrive after the cards before it (pass the row's position in its list).
    func cascade(_ index: Int) -> some View { modifier(Cascade(index: index)) }
    /// Pop whenever `value` changes.
    func pop<V: Equatable>(on value: V, scale: CGFloat = 1.28) -> some View { modifier(PopOnChange(value: value, scale: scale)) }
    /// A little shake every few seconds while `active`.
    func wiggle(_ active: Bool = true, period: Double = 3.2) -> some View { modifier(Wiggle(active: active, period: period)) }
    /// Float gently up and down.
    func bob(_ amount: CGFloat = 4, period: Double = 1.6) -> some View { modifier(Bob(amount: amount, period: period)) }
    /// A periodic glint across `shape`.
    func shine<S: Shape>(_ shape: S, active: Bool = true, period: Double = 3.4) -> some View { modifier(Shine(shape: shape, active: active, period: period)) }
}
