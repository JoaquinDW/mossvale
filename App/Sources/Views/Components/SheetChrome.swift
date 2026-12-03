import SwiftUI

// MARK: - Sheet chrome

/// The page behind every sheet: warm cream that fades to a deeper parchment, with a faint fibre texture
/// drawn once so it reads as paper rather than a flat fill.
struct SheetBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Brand.Palette.sheet, Brand.Palette.sheetDeep], startPoint: .top, endPoint: .bottom)
            Canvas { ctx, size in
                // Deterministic speckle so the texture never shimmers between renders.
                var seed: UInt64 = 0x9E3779B97F4A7C15
                func next() -> Double {
                    seed = seed &* 6364136223846793005 &+ 1442695040888963407
                    return Double(seed >> 33) / Double(1 << 31)
                }
                for _ in 0..<260 {
                    let p = CGPoint(x: next() * size.width, y: next() * size.height)
                    let r = 0.6 + next() * 1.4
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x, y: p.y, width: r, height: r)),
                             with: .color(Brand.Palette.wood.opacity(0.05 + next() * 0.05)))
                }
            }
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Round close button in the sheet header: ink cross on parchment, always high contrast.
struct SheetCloseButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(Brand.Palette.ink)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Brand.Palette.paperDeep.opacity(0.75)))
                .overlay(Circle().strokeBorder(Brand.Palette.line, lineWidth: 1.5))
                .contentShape(Circle())
        }
        .buttonStyle(SquishButtonStyle())
        .accessibilityLabel(L("close"))
    }
}

/// The header every sheet shares: its painted icon (which drops in with a little bounce), a serif title in
/// ink, an optional line under it, anything extra (coins…) and the close button. A gold rule separates it
/// from the page, which scrolls underneath.
struct SheetHeader<Accessory: View>: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(GameStore.self) private var store: GameStore?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let title: String
    var subtitle: String?
    var icon: String?
    var symbol: String = "leaf.fill"
    @ViewBuilder var accessory: Accessory
    @State private var shown = false

    var body: some View {
        HStack(spacing: 12) {
            if let icon {
                GameIcon(name: icon, fallback: symbol, size: 38, tint: Brand.Palette.wood)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(LinearGradient(colors: [Brand.Palette.card, Brand.Palette.paper], startPoint: .top, endPoint: .bottom)))
                    .overlay(Circle().strokeBorder(Brand.Palette.gold, lineWidth: 1.5))
                    .shadow(color: Brand.Palette.wood.opacity(0.25), radius: 3, y: 2)
                    .rotationEffect(.degrees(shown || reduceMotion ? 0 : -18))
                    .scaleEffect(shown || reduceMotion ? 1 : 0.55)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(Brand.Typeface.title(.title2)).foregroundStyle(Brand.Palette.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle).font(.footnote.weight(.semibold)).foregroundStyle(Brand.Palette.inkSoft).lineLimit(3)
                }
            }
            Spacer(minLength: 6)
            accessory
            SheetCloseButton { dismiss() }
        }
        .padding(.horizontal, 16).padding(.top, 22).padding(.bottom, 12)
        .background {
            Brand.Palette.sheet.opacity(0.96)
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [Brand.Palette.gold.opacity(0), Brand.Palette.gold, Brand.Palette.gold.opacity(0)], startPoint: .leading, endPoint: .trailing)
                        .frame(height: 1.5)
                }
                .shadow(color: Brand.Palette.wood.opacity(0.12), radius: 6, y: 4)
                .ignoresSafeArea(edges: .top)
        }
        .onAppear {
            store?.feedback.duck(true)
            store?.feedback.play(.sheet)
            guard !shown else { return }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.5).delay(0.1)) { shown = true }
        }
        .onDisappear { store?.feedback.duck(false) }
    }
}

extension View {
    /// Dresses a sheet's root content: cream page, shared header with a close button, no system bar.
    func gameSheet(_ title: String, subtitle: String? = nil, icon: String? = nil, symbol: String = "leaf.fill") -> some View {
        gameSheet(title, subtitle: subtitle, icon: icon, symbol: symbol) { EmptyView() }
    }

    func gameSheet<A: View>(_ title: String, subtitle: String? = nil, icon: String? = nil, symbol: String = "leaf.fill",
                            @ViewBuilder accessory: () -> A) -> some View {
        self
            .environment(\.onDark, false)
            .scrollContentBackground(.hidden)
            .background(SheetBackground())
            .safeAreaInset(edge: .top, spacing: 0) {
                SheetHeader(title: title, subtitle: subtitle, icon: icon, symbol: symbol, accessory: accessory)
            }
            .toolbar(.hidden, for: .navigationBar)
            .presentationBackground(Brand.Palette.sheet)
            .presentationCornerRadius(30)
            .presentationDragIndicator(.visible)
    }

    /// For sheets with their own hero header (a building, a villager): the same cream page and round close
    /// button floating in the corner, without the shared title bar.
    func gameSheetPlain() -> some View {
        modifier(PlainSheetChrome())
    }
}

private struct PlainSheetChrome: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    @Environment(GameStore.self) private var store: GameStore?
    func body(content: Content) -> some View {
        content
            .environment(\.onDark, false)
            .scrollContentBackground(.hidden)
            .background(SheetBackground())
            .toolbar(.hidden, for: .navigationBar)
            .overlay(alignment: .topTrailing) {
                SheetCloseButton { dismiss() }
                    .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                    .padding(.top, 14).padding(.trailing, 14)
            }
            .presentationBackground(Brand.Palette.sheet)
            .presentationCornerRadius(30)
            .presentationDragIndicator(.visible)
            .onAppear { store?.feedback.duck(true); store?.feedback.play(.sheet) }
            .onDisappear { store?.feedback.duck(false) }
    }
}
