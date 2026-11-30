import SwiftUI
import MossvaleEngine

struct CollectionBookView: View {
    @Environment(GameStore.self) private var store
    @State private var page = "crops"
    @State private var detail: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                if let s = store.state {
                    VStack(alignment: .leading, spacing: 14) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(store.content.collections) { c in
                                    let done = s.completedPages.contains(c.id)
                                    Button { page = c.id } label: {
                                        Label(store.t(c.name), systemImage: done ? "checkmark.seal.fill" : "book")
                                            .font(.subheadline.weight(.semibold))
                                            .padding(.horizontal, 12).padding(.vertical, 8)
                                            .background(Capsule().fill(page == c.id ? Brand.Palette.moss : Brand.Palette.card))
                                            .overlay(Capsule().strokeBorder(page == c.id ? Brand.Palette.goldLight : Brand.Palette.line, lineWidth: 1.5))
                                            .foregroundStyle(page == c.id ? Brand.Palette.creamText : Brand.Palette.ink)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityAddTraits(page == c.id ? .isSelected : [])
                                }
                            }
                        }
                        if let c = store.content.collections.first(where: { $0.id == page }) {
                            let items = store.content.collectionItems[c.id] ?? []
                            let found = items.filter { s.discovered.contains($0.id) }.count
                            PaperCard(padding: 12) {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(store.t(c.name)).font(Brand.Typeface.title(.title3))
                                        Spacer()
                                        Text(L("book.count", found, items.count)).font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
                                    }
                                    LevelBar(progress: Double(found) / Double(max(1, items.count)), tint: Brand.Palette.moss, label: store.t(c.name))
                                    Label(s.completedPages.contains(c.id) ? L("book.complete") : L("book.bonus", store.unlockText(c.bonus)),
                                          systemImage: s.completedPages.contains(c.id) ? "checkmark.seal.fill" : "gift")
                                        .font(.caption).foregroundStyle(s.completedPages.contains(c.id) ? Brand.Palette.moss : Brand.Palette.inkSoft)
                                }
                            }
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                                ForEach(items) { i in entry(i, s) }
                            }
                        }
                    }
                    .padding()
                }
            }
            .environment(\.onDark, true)
            .background(BoardBackground())
            .navigationTitle(L("book.title"))
            .sheet(item: Binding(get: { detail.map(IDWrap.init) }, set: { detail = $0?.id })) { w in
                CollectionEntrySheet(itemID: w.id).presentationDetents([.medium])
            }
        }
    }

    private func entry(_ i: ItemDef, _ s: GameState) -> some View {
        let known = s.discovered.contains(i.id)
        let stars = store.engine.collectionStars(i.id, s)
        return Button { detail = i.id } label: {
            VStack(spacing: 6) {
                ItemIcon(item: i, size: 54, silhouette: !known)
                Text(known ? store.t(i.name) : "?").font(.caption.weight(.semibold)).lineLimit(2).multilineTextAlignment(.center)
                    .foregroundStyle(known ? Brand.Palette.ink : Brand.Palette.inkSoft)
                HStack(spacing: 1) {
                    ForEach(0..<3, id: \.self) { k in
                        Image(systemName: k < stars ? "star.fill" : "star").font(.system(size: 8)).foregroundStyle(Brand.Palette.honey)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 110)
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 14).fill(known ? Brand.Palette.card : Brand.Palette.paperDeep.opacity(0.75)))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(known ? Brand.Palette.gold : Brand.Palette.woodLight.opacity(0.6), lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(known ? "\(store.t(i.name)), \(stars) ★" : L("book.unknown"))
    }
}

struct CollectionEntrySheet: View {
    @Environment(GameStore.self) private var store
    let itemID: String
    var body: some View {
        if let s = store.state, let i = store.content.itemByID[itemID] {
            let known = s.discovered.contains(i.id)
            let producers = store.content.producers[i.id] ?? []
            VStack(spacing: 14) {
                ItemIcon(item: i, size: 96, silhouette: !known)
                Text(known ? store.t(i.name) : L("book.unknown")).font(Brand.Typeface.title(.title2))
                if known {
                    Text(L("book.lifetime", (s.lifetime[i.id] ?? 0).formatted())).font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
                    Text(L("book.stars", (store.content.balance.collectionStars ?? []).map { $0.formatted() }.joined(separator: " · ")))
                        .font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                }
                if let p = producers.first {
                    Text(L("book.found.by", known || store.engine.isUnlocked(p, s) ? store.t(p.name) : store.lockText(store.engine.lockReason(p, s)!)))
                        .font(.subheadline).multilineTextAlignment(.center)
                }
                Spacer()
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .background(PaperBackground())
        }
    }
}
