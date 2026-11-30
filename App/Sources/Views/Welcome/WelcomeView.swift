import SwiftUI
import MossvaleEngine

/// The whole valley as it could be, slowly revealed, and one promise.
struct WelcomeView: View {
    var onBegin: () -> Void
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false

    var body: some View {
        ZStack {
            BoardBackground()
            VStack(spacing: 18) {
                Spacer(minLength: 20)
                StaticBoard(restored: true)
                    .padding(.horizontal, 8)
                    .scaleEffect(revealed || reduceMotion ? 1 : 0.92)
                    .opacity(revealed || reduceMotion ? 1 : 0)
                    .accessibilityHidden(true)
                VStack(spacing: 10) {
                    Text(Brand.name)
                        .font(Brand.Typeface.display())
                        .foregroundStyle(Brand.Palette.goldLight)
                        .shadow(color: .black.opacity(0.5), radius: 4, y: 2)
                    Text(L("welcome.promise"))
                        .font(Brand.Typeface.title(.title3))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Brand.Palette.creamText)
                    Text(L("welcome.sub"))
                        .font(.callout)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Brand.Palette.creamText.opacity(0.8))
                        .padding(.horizontal)
                }
                .opacity(revealed || reduceMotion ? 1 : 0)
                .offset(y: revealed || reduceMotion ? 0 : 16)
                Spacer(minLength: 10)
                Button(L("welcome.begin"), action: onBegin)
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, 24)
                    .opacity(revealed || reduceMotion ? 1 : 0)
            }
            .padding(.bottom, 20)
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 2.0)) { revealed = true }
        }
    }
}

/// The board drawn from board.json without a save (welcome, marketing). All buildings in one state.
struct StaticBoard: View {
    @Environment(GameStore.self) private var store
    var restored: Bool
    var body: some View {
        let rows = store.content.board.rows
        let cols = CGFloat(rows.map(\.count).max() ?? 5)
        GeometryReader { g in
            let w = g.size.width / (cols * 0.9 + 0.15)
            ZStack(alignment: .topLeading) {
                ForEach(Array(rows.enumerated()), id: \.offset) { r, row in
                    ForEach(Array(row.enumerated()), id: \.offset) { c, raw in
                        Group {
                            switch BoardDef.parse(raw) {
                            case .building(let id): ArtImage(name: store.buildingTileArt(id, restored: restored))
                            case .zone(let z): ArtImage(name: "zone_\(z)")
                            case .decor(let n): ArtImage(name: "tile_\(n)")
                            case .empty: Color.clear
                            }
                        }
                        .frame(width: w, height: w)
                        .offset(x: CGFloat(c) * w * 0.9 + (r % 2 == 1 ? w * 0.45 : 0), y: CGFloat(r) * w * 0.5)
                        .zIndex(Double(r))
                    }
                }
            }
        }
        .aspectRatio((cols * 0.9 + 0.15) / (CGFloat(rows.count - 1) * 0.5 + 1), contentMode: .fit)
    }
}
