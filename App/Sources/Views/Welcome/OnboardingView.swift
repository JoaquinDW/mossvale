import SwiftUI
import MossvaleEngine

/// Three steps: language, name, first activity. Ends in the game with turnips already growing.
struct OnboardingView: View {
    @Environment(GameStore.self) private var store
    @State private var step = 1
    @State private var name = ""
    @FocusState private var nameFocused: Bool

    var body: some View {
        ZStack {
            BoardBackground()
            VStack(alignment: .leading, spacing: 14) {
                Text(L("onb.step", step))
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Brand.Palette.goldLight)
                PaperCard(padding: 20) {
                    switch step {
                    case 1: languageStep
                    case 2: nameStep
                    default: firstJobStep
                    }
                }
                Spacer()
            }
            .padding(20)
            .animation(.easeInOut(duration: 0.25), value: step)
        }
    }

    private var languageStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L("onb.language.title")).font(Brand.Typeface.display(.title)).foregroundStyle(Brand.Palette.ink)
            ForEach([("en", "English"), ("es", "Español")], id: \.0) { code, label in
                Button {
                    store.settings.language = code
                } label: {
                    HStack {
                        Text(label).font(.title3.weight(.semibold)).foregroundStyle(Brand.Palette.ink)
                        Spacer()
                        if store.settings.language == code { Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.Palette.moss) }
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 14).fill(Brand.Palette.card))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(store.settings.language == code ? Brand.Palette.moss : Brand.Palette.line))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(store.settings.language == code ? .isSelected : [])
            }
            Button(L("continue")) { step = 2 }.buttonStyle(PrimaryButtonStyle()).padding(.top, 8)
        }
    }

    private var nameStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L("onb.name.title")).font(Brand.Typeface.display(.title)).foregroundStyle(Brand.Palette.ink)
            HStack(spacing: 14) {
                ArtImage(name: "char_farmer_idle", contentMode: .fit).frame(width: 70, height: 110)
                TextField(L("onb.name.placeholder"), text: $name)
                    .font(.title3)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .focused($nameFocused)
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 14).fill(Brand.Palette.card))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Brand.Palette.line))
            }
            Button(L("continue")) { nameFocused = false; step = 3 }.buttonStyle(PrimaryButtonStyle()).padding(.top, 8)
        }
        .onAppear { nameFocused = true }
    }

    private var firstJobStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L("onb.first.title")).font(Brand.Typeface.display(.title)).foregroundStyle(Brand.Palette.ink)
            ZStack {
                RadialGradient(colors: [Color(hex: 0x2B5653), Brand.Palette.backdropDeep], center: .center, startRadius: 10, endRadius: 200)
                ArtImage(name: "zone_garden_plots").padding(10)
            }
            .frame(height: 210)
            .clipShape(RoundedRectangle(cornerRadius: Brand.Metrics.corner))
            .overlay(RoundedRectangle(cornerRadius: Brand.Metrics.corner).strokeBorder(Brand.Palette.woodLight, lineWidth: 2))
            .accessibilityHidden(true)
            Text(L("onb.first.body")).font(.body).foregroundStyle(Brand.Palette.ink)
            Label(L("onb.first.hint"), systemImage: "moon.zzz").font(.footnote).foregroundStyle(Brand.Palette.inkSoft)
            Button {
                store.createGame(name: name)
            } label: {
                Label(L("onb.first.cta"), systemImage: "leaf.fill")
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 8)
        }
    }
}
