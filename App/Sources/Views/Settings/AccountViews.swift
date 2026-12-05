import SwiftUI
import MossvaleEngine

/// The account row in Settings: sign in to keep a copy of the farm in the cloud, or manage it once signed in.
struct AccountSection: View {
    @Environment(GameStore.self) private var store
    @Binding var showSheet: Bool
    @State private var confirmDelete = false
    @State private var confirmSignOut = false

    var body: some View {
        let a = store.account
        Section {
            if a.isSignedIn {
                HStack(spacing: 12) {
                    Image(systemName: a.conflict != nil ? "exclamationmark.icloud.fill" : "checkmark.icloud.fill")
                        .font(.title3).foregroundStyle(a.conflict != nil ? Brand.Palette.terracotta : Brand.Palette.moss).frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(a.email ?? L("account.signedIn")).font(.subheadline.weight(.semibold)).lineLimit(1)
                        if let at = a.lastSyncedAt {
                            TimelineView(.periodic(from: .now, by: 30)) { _ in
                                Text(L("cloud.when", at.formatted(Date.RelativeFormatStyle(presentation: .named, locale: Locale(identifier: store.settings.language)))))
                                    .font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                            }
                        } else {
                            Text(L("cloud.never")).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                if a.conflict != nil {
                    Button(L("cloud.conflict.open")) { showSheet = true }.foregroundStyle(Brand.Palette.terracotta)
                }
                Button(L("cloud.upload")) { Task { await store.uploadNow() } }
                    .foregroundStyle(Brand.Palette.moss).disabled(a.busy)
                Button(L("account.signout")) { confirmSignOut = true }
                    .foregroundStyle(Brand.Palette.moss).disabled(a.busy)
                    .confirmationDialog(L("account.signout.confirm"), isPresented: $confirmSignOut, titleVisibility: .visible) {
                        Button(L("account.signout")) { Task { await a.signOut() } }
                        Button(L("cancel"), role: .cancel) {}
                    } message: { Text(L("account.signout.sub")) }
                Button(L("account.delete"), role: .destructive) { confirmDelete = true }
                    .foregroundStyle(Brand.Palette.terracotta).disabled(a.busy)
                    .confirmationDialog(L("account.delete.confirm"), isPresented: $confirmDelete, titleVisibility: .visible) {
                        Button(L("account.delete"), role: .destructive) {
                            Task { if await a.deleteAccount() { store.toast(L("account.deleted"), symbol: "checkmark.circle.fill") } else if let e = a.error { store.refuse(e) } }
                        }
                        Button(L("cancel"), role: .cancel) {}
                    } message: { Text(L("account.delete.sub")) }
            } else {
                Button { showSheet = true } label: {
                    Label(L("account.signin"), systemImage: "icloud.and.arrow.up.fill")
                }
                .foregroundStyle(Brand.Palette.moss)
            }
        } header: {
            Text(L("account.section")).font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.wood).textCase(nil)
        } footer: {
            Text(L(a.isSignedIn ? "account.footer.in" : "account.footer.out")).font(.footnote).foregroundStyle(Brand.Palette.inkSoft)
        }
        .listRowBackground(Brand.Palette.card)
    }
}

/// Sign in with a code sent by email, then (if both have progress) choose which farm to keep.
struct AccountSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var code = ""
    @FocusState private var focused: Bool

    var body: some View {
        let a = store.account
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let c = a.conflict {
                        conflict(c)
                    } else {
                        switch a.phase {
                        case .signedOut: emailStep
                        case .codeSent(let mail): codeStep(mail)
                        case .signedIn: done
                        }
                    }
                    if let e = a.error {
                        Label(e, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote).foregroundStyle(Brand.Palette.ink)
                            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Brand.Palette.paperDeep.opacity(0.5)))
                    }
                    if a.busy { ProgressView().frame(maxWidth: .infinity) }
                }
                .padding(20)
            }
            .gameSheet(L("account.title"), icon: "ui_gear", symbol: "icloud.fill")
        }
        .onAppear { store.account.error = nil; focused = true }
    }

    private var emailStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("account.pitch")).font(.callout).foregroundStyle(Brand.Palette.inkSoft).fixedSize(horizontal: false, vertical: true)
            TextField(L("account.email"), text: $email)
                .textContentType(.emailAddress).keyboardType(.emailAddress)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .focused($focused)
                .padding(12).background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Brand.Palette.card))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Brand.Palette.line, lineWidth: 1))
                .submitLabel(.send)
                .onSubmit { send() }
            Button(L("account.sendcode")) { send() }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(store.account.busy || !email.contains("@"))
        }
    }

    private func codeStep(_ mail: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("account.codesent", mail)).font(.callout).foregroundStyle(Brand.Palette.inkSoft).fixedSize(horizontal: false, vertical: true)
            TextField(L("account.code"), text: $code)
                .textContentType(.oneTimeCode).keyboardType(.numberPad)
                .font(Brand.Typeface.number(.title2))
                .focused($focused)
                .padding(12).background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Brand.Palette.card))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Brand.Palette.line, lineWidth: 1))
            Button(L("account.verify")) {
                Task { if await store.account.verify(code: code) { await store.reconcileCloud() } }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(store.account.busy || code.filter(\.isNumber).count < 4)
            HStack {
                Button(L("account.resend")) { Task { await store.account.sendCode(to: mail) } }
                Spacer()
                Button(L("account.otheremail")) { code = ""; store.account.changeEmail() }
            }
            .buttonStyle(SoftButtonStyle(color: Brand.Palette.inkSoft))
            .disabled(store.account.busy)
        }
    }

    private var done: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(L("account.ready"), systemImage: "checkmark.icloud.fill")
                .font(Brand.Typeface.title(.title3)).foregroundStyle(Brand.Palette.moss)
            Text(L("account.ready.sub")).font(.callout).foregroundStyle(Brand.Palette.inkSoft).fixedSize(horizontal: false, vertical: true)
            Button(L("done")) { dismiss() }.buttonStyle(PrimaryButtonStyle())
        }
    }

    private func conflict(_ c: CloudSummary) -> some View {
        let local = store.state?.totalActions ?? 0
        let when = Date(timeIntervalSince1970: c.savedAt).formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: Locale(identifier: store.settings.language)))
        return VStack(alignment: .leading, spacing: 12) {
            Text(L("cloud.conflict.title")).font(Brand.Typeface.title(.title3)).foregroundStyle(Brand.Palette.ink)
            Text(L("cloud.conflict.body")).font(.callout).foregroundStyle(Brand.Palette.inkSoft).fixedSize(horizontal: false, vertical: true)
            PaperCard(padding: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Label(L("cloud.conflict.cloud", c.totalActions.formatted(), when), systemImage: "icloud.fill")
                    Label(L("cloud.conflict.local", local.formatted()), systemImage: "iphone")
                }
                .font(.subheadline).foregroundStyle(Brand.Palette.ink)
            }
            Button(L("cloud.conflict.usecloud")) { Task { await store.useCloudFarm(); if store.account.error == nil { dismiss() } } }
                .buttonStyle(PrimaryButtonStyle()).disabled(store.account.busy)
            Button(L("cloud.conflict.keep")) { Task { await store.keepThisFarm(); if store.account.error == nil { dismiss() } } }
                .buttonStyle(SoftButtonStyle()).disabled(store.account.busy)
            Text(L("cloud.conflict.note")).font(.caption).foregroundStyle(Brand.Palette.inkSoft)
        }
    }

    private func send() {
        Task { await store.account.sendCode(to: email); if case .codeSent = store.account.phase { focused = true } }
    }
}

/// Developer tools (debug builds and admin accounts): free gems and coins, Pro without buying, finish every timer.
struct DevToolsSection: View {
    @Environment(GameStore.self) private var store
    var body: some View {
        @Bindable var store = store
        Section {
            HStack {
                Text(L("dev.gems"))
                Spacer()
                Button("+100") { store.devAddGems(100) }.buttonStyle(SoftButtonStyle())
                Button("+1.000") { store.devAddGems(1000) }.buttonStyle(SoftButtonStyle())
            }
            HStack {
                Text(L("dev.coins"))
                Spacer()
                Button("+10.000") { store.devAddCoins(10_000) }.buttonStyle(SoftButtonStyle())
            }
            Toggle(L("dev.pro"), isOn: $store.devPro)
            Button(L("dev.finish")) { store.devFinishAll() }.foregroundStyle(Brand.Palette.moss)
        } header: {
            Label(L("dev.section"), systemImage: "wrench.and.screwdriver.fill")
                .font(Brand.Typeface.title(.headline)).foregroundStyle(Brand.Palette.wood).textCase(nil)
        } footer: {
            Text(L(store.account.isAdmin ? "dev.footer.admin" : "dev.footer.debug")).font(.footnote).foregroundStyle(Brand.Palette.inkSoft)
        }
        .listRowBackground(Brand.Palette.card)
    }
}
