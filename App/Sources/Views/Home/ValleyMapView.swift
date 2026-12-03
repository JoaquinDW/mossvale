import SwiftUI
import MossvaleEngine

/// The Valley tab: the board of painted tiles at full size, pinch (or double-tap) to zoom and drag to look
/// around. Tap a building to restore or improve it, or a zone to work there.
struct ValleyMapView: View {
    @Environment(GameStore.self) private var store
    @State private var zoom: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    var body: some View {
        NavigationStack {
            GeometryReader { g in
                let scale = min(2.6, max(1, zoom * pinch))
                ScrollView([.horizontal, .vertical]) {
                    if let s = store.state {
                        ValleyBoard(state: s, width: (g.size.width - 16) * scale, maxTile: 210 * scale, showsCount: false)
                            .padding(8)
                            .frame(minWidth: g.size.width, minHeight: g.size.height * 0.8)
                    }
                }
                .scrollIndicators(.hidden)
                .defaultScrollAnchor(.center)
                .gesture(
                    MagnifyGesture()
                        .updating($pinch) { v, st, _ in st = v.magnification }
                        .onEnded { v in zoom = min(2.6, max(1, zoom * v.magnification)) }
                )
                .onTapGesture(count: 2) { withAnimation(.spring(response: 0.4)) { zoom = zoom > 1.3 ? 1 : 2 } }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if let s = store.state { header(s) }
            }
            .background(BoardBackground())
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func header(_ s: GameState) -> some View {
        let restored = store.content.buildings.filter { s.isRestored($0.id) }.count
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L("tab.valley")).font(Brand.Typeface.display(.title2)).foregroundStyle(Brand.Palette.creamText)
                Text(L("home.restored.count", restored, store.content.buildings.count))
                    .font(.caption.weight(.semibold)).foregroundStyle(Brand.Palette.creamText.opacity(0.8))
            }
            Spacer(minLength: 6)
            if let b = store.engine.nextBuilding(s) {
                Button { store.selectedBuilding = b.id } label: { NextBuildingTeaser(building: b, state: s) }
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(.black.opacity(0.25))
        .overlay(alignment: .bottom) {
            Text(L("valley.zoom.hint")).font(.caption2).foregroundStyle(Brand.Palette.creamText.opacity(0.6)).offset(y: 16)
        }
    }
}
