import SwiftUI
import MossvaleEngine

/// One line of a scene: the speaker's portrait and a paper speech bubble with their name.
struct DialogueLine: View {
    @Environment(GameStore.self) private var store
    let line: StoriesDef.Line
    var portrait: CGFloat = 40

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ArtImage(name: "villager_\(line.who)", contentMode: .fill)
                .frame(width: portrait, height: portrait).clipShape(Circle())
                .overlay(Circle().strokeBorder(Brand.Palette.gold, lineWidth: 1.5))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(store.villagerName(line.who)).font(.caption.weight(.heavy)).foregroundStyle(Brand.Palette.moss)
                Text(store.t(line.text)).font(.subheadline).foregroundStyle(Brand.Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Brand.Palette.paper))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Brand.Palette.line, lineWidth: 1))
        }
        .accessibilityElement(children: .combine)
    }
}

/// A whole scene, line by line.
struct DialogueScene: View {
    let lines: [StoriesDef.Line]
    var portrait: CGFloat = 40
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, l in DialogueLine(line: l, portrait: portrait) }
        }
    }
}

/// "Chapter 3 of 7 · The cellar" with a dot per chapter.
struct ChapterHeader: View {
    @Environment(GameStore.self) private var store
    let request: RequestDef
    let state: GameState
    var body: some View {
        let p = store.engine.storyProgress(request.villager, state)
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(L("story.chapter", request.order, p.total)).font(.caption2.weight(.heavy)).foregroundStyle(Brand.Palette.inkSoft)
                Text(store.engine.chapter(request.id).map { store.t($0.title) } ?? store.villagerName(request.villager))
                    .font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.ink)
            }
            Spacer(minLength: 4)
            StoryDots(done: p.done, total: p.total)
        }
    }
}

struct StoryDots: View {
    let done: Int
    let total: Int
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<total, id: \.self) { i in
                Circle().fill(i < done ? Brand.Palette.gold : Brand.Palette.paperDeep)
                    .overlay(Circle().strokeBorder(i == done ? Brand.Palette.gold : .clear, lineWidth: 1.5))
                    .frame(width: 8, height: 8)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(L("story.progress", done, total))
    }
}

/// The villager's story so far: arc title and goal, progress, and every finished chapter to re-read.
struct StoryArcCard: View {
    @Environment(GameStore.self) private var store
    let villager: VillagerDef
    let state: GameState
    @State private var open: String?

    var body: some View {
        let p = store.engine.storyProgress(villager.id, state)
        let done = store.engine.finishedChapters(villager.id, state)
        PaperCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("story.title")).font(.caption2.weight(.heavy)).foregroundStyle(Brand.Palette.inkSoft)
                        if let a = store.engine.arc(villager.id) {
                            Text(store.t(a.title)).font(Brand.Typeface.title(.title3)).foregroundStyle(Brand.Palette.ink)
                            Text(store.t(a.goal)).font(.subheadline).foregroundStyle(Brand.Palette.inkSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 6)
                    Text("\(p.done)/\(p.total)").font(Brand.Typeface.number(.headline)).foregroundStyle(Brand.Palette.moss)
                }
                StoryDots(done: p.done, total: p.total)
                if !done.isEmpty {
                    Divider().overlay(Brand.Palette.line)
                    ForEach(done, id: \.id) { r in
                        let ch = store.engine.chapter(r.id)
                        Button { withAnimation(.snappy) { open = open == r.id ? nil : r.id } } label: {
                            HStack {
                                Image(systemName: "checkmark.seal.fill").foregroundStyle(Brand.Palette.gold)
                                Text(L("story.chapter.short", r.order) + " · " + (ch.map { store.t($0.title) } ?? ""))
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                                Spacer()
                                Image(systemName: open == r.id ? "chevron.up" : "chevron.down").font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                            }
                        }
                        .buttonStyle(.plain)
                        if open == r.id, let ch {
                            DialogueScene(lines: ch.intro + ch.outro, portrait: 32).padding(.leading, 4)
                        }
                    }
                }
            }
        }
    }
}
