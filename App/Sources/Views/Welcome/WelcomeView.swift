import SwiftUI
import MossvaleEngine

/// The whole valley as it could be, slowly revealed, and one promise.
struct WelcomeView: View {
    var onBegin: () -> Void
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false
    @State private var showAccount = false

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
                if CloudConfig.isConfigured {
                    Button(L("welcome.restore")) { showAccount = true }
                        .buttonStyle(SoftButtonStyle(color: Brand.Palette.creamText))
                        .opacity(revealed || reduceMotion ? 1 : 0)
                }
            }
            .padding(.bottom, 20)
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 2.0)) { revealed = true }
        }
        .sheet(isPresented: $showAccount) { AccountSheet() }
    }
}

/// The whole board from board.json without a save (welcome screen): the valley as it could be.
struct StaticBoard: View {
    @Environment(GameStore.self) private var store
    var restored: Bool
    var body: some View {
        let cells = store.content.board.cells
        let box = BoardLayout.bounds(cells)
        GeometryReader { g in
            let w = g.size.width / box.width
            ZStack(alignment: .topLeading) {
                ForEach(cells, id: \.at) { c in
                    let p = BoardLayout.unit(c)
                    Group {
                        switch c.kind {
                        case .building(let id): ArtImage(name: store.buildingTileArt(id, restored: restored))
                        case .zone(let z): ArtImage(name: "zone_\(z)")
                        case .decor(let n): ArtImage(name: "tile_\(n)")
                        case .empty: Color.clear
                        }
                    }
                    .frame(width: w, height: w)
                    .offset(x: (p.x - box.minX) * w, y: (p.y - box.minY) * w)
                    .zIndex(Double(c.row))
                }
            }
        }
        .aspectRatio(box.width / box.height, contentMode: .fit)
    }
}
