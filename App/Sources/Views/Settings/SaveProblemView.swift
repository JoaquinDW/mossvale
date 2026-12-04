import SwiftUI
import MossvaleEngine

/// Shown instead of the farm when the save can't be loaded safely. It says what happened, that nothing was
/// deleted, and what the player can do. Starting over asks twice and still keeps the old copies aside.
struct SaveProblemView: View {
    @Environment(GameStore.self) private var store
    let problem: SaveProblem
    @State private var confirmStartOver = false
    @State private var trying = false

    var body: some View {
        ZStack {
            BoardBackground()
            VStack(spacing: 16) {
                Spacer(minLength: 20)
                ArtImage(name: "villager_tomas").frame(width: 120, height: 120)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(Brand.Palette.goldLight, lineWidth: 3))
                    .shadow(color: .black.opacity(0.4), radius: 8, y: 4)
                    .accessibilityHidden(true)
                PaperCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Label(L(problem == .tooNew ? "saveprob.new.title" : "saveprob.read.title"),
                              systemImage: problem == .tooNew ? "arrow.down.app.fill" : "exclamationmark.triangle.fill")
                            .font(Brand.Typeface.title(.title3)).foregroundStyle(Brand.Palette.ink)
                        Text(L(problem == .tooNew ? "saveprob.new.body" : "saveprob.read.body"))
                            .font(.callout).foregroundStyle(Brand.Palette.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 20)
                Spacer(minLength: 10)
                VStack(spacing: 10) {
                    if problem == .tooNew {
                        Link(destination: Brand.appStoreURL) { Text(L("saveprob.update")).frame(maxWidth: .infinity) }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                    Button {
                        trying = true
                        store.retryLoad()
                        trying = false
                    } label: {
                        Text(L("saveprob.retry")).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(problem == .tooNew ? AnyButtonStyle(SoftButtonStyle()) : AnyButtonStyle(PrimaryButtonStyle()))
                    .disabled(trying)
                    if problem == .unreadable {
                        Button(L("saveprob.startover")) { confirmStartOver = true }
                            .buttonStyle(SoftButtonStyle())
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
        }
        .confirmationDialog(L("saveprob.startover.confirm"), isPresented: $confirmStartOver, titleVisibility: .visible) {
            Button(L("saveprob.startover"), role: .destructive) { store.startOverAfterProblem() }
            Button(L("cancel"), role: .cancel) {}
        } message: {
            Text(L("saveprob.startover.sub"))
        }
    }
}

/// Lets one button pick between two styles.
struct AnyButtonStyle: ButtonStyle {
    private let make: (Configuration) -> AnyView
    init<S: ButtonStyle>(_ style: S) { make = { AnyView(style.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}
