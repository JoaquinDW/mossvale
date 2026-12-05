import SwiftUI
import MossvaleEngine

/// Settings in the game's own look: the cream sheet page, parchment rows with ink text,
/// wood section headers and wood-and-moss switches instead of the stock white list.
struct SettingsView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var notifDenied = false
    @State private var showAccount = false

    var body: some View {
        @Bindable var settings = store.settings
        NavigationStack {
            Form {
                Section {
                    LanguageChoice(selection: $settings.language)
                } header: { header(L("set.language")) }
                .listRowBackground(Brand.Palette.card)

                Section {
                    Toggle(L("set.ambient"), isOn: $settings.ambientSound)
                        .onChange(of: settings.ambientSound) { _, on in on ? store.feedback.setAmbient(store.currentZone) : store.feedback.setAmbient(nil) }
                    Toggle(L("set.music"), isOn: $settings.music)
                        .onChange(of: settings.music) { _, on in store.feedback.setMusic(on ? Feedback.track(for: store.tab) : nil) }
                    Toggle(L("set.ui"), isOn: $settings.uiSounds)
                    Toggle(L("set.haptics"), isOn: $settings.haptics)
                } header: { header(L("set.sound")) } footer: { footer(L("set.motion")) }
                .listRowBackground(Brand.Palette.card)

                Section {
                    Toggle(L("set.notif.cap"), isOn: $settings.notifyCap)
                    Toggle(L("set.notif.craft"), isOn: $settings.notifyCraft)
                    Toggle(L("set.notif.garden"), isOn: $settings.notifyGarden)
                } header: { header(L("set.notifications")) } footer: {
                    if notifDenied { footer(L("set.notif.denied")) }
                }
                .listRowBackground(Brand.Palette.card)
                .onChange(of: settings.notifyCap) { _, on in if on { askNotifications() } }
                .onChange(of: settings.notifyCraft) { _, on in if on { askNotifications() } }
                .onChange(of: settings.notifyGarden) { _, on in if on { askNotifications() } }

                if CloudConfig.isConfigured { AccountSection(showSheet: $showAccount) }

                if store.devToolsAvailable { DevToolsSection() }

                Section {
                    SaveStatusRow()
                    Button(L("save.now")) { store.saveNow() }
                        .foregroundStyle(Brand.Palette.moss)
                    if AppSettings.cloudKitAvailable {
                        Toggle(L("set.icloud"), isOn: $settings.iCloudBackup)
                    }
                    if let url = store.saves.exportURL {
                        ShareLink(item: url, preview: SharePreview(L("save.export.name"))) { Text(L("save.export")) }
                            .foregroundStyle(Brand.Palette.moss)
                    }
                } header: { header(L("save.section")) } footer: {
                    footer(L(AppSettings.cloudKitAvailable ? "set.icloud.sub" : "save.device.sub"))
                }
                .listRowBackground(Brand.Palette.card)


                Section {
                    Button(L("pro.name")) { dismiss(); store.showPaywall = true }
                        .fontWeight(.semibold).foregroundStyle(Brand.Palette.moss)
                    Button(L("pro.restore")) { Task { await store.restorePurchases() } }
                        .disabled(store.purchases.busy)
                        .foregroundStyle(Brand.Palette.moss)
                } header: { header(L("set.purchases")) }
                .listRowBackground(Brand.Palette.card)

                Section {
                    Text(L("set.version", Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"))
                    Text(L("set.content", store.content.contentVersion))
                } header: { header(L("set.about")) }
                .listRowBackground(Brand.Palette.card)
                .foregroundStyle(Brand.Palette.inkSoft)
            }
            .foregroundStyle(Brand.Palette.ink)
            .tint(Brand.Palette.moss)
            .toggleStyle(GameToggleStyle())
            .listRowSeparatorTint(Brand.Palette.line.opacity(0.5))
            .environment(\.defaultMinListRowHeight, 50)
            .gameSheet(L("set.title"), icon: "ui_gear", symbol: "gearshape.fill")
        }
        .sheet(isPresented: $showAccount) { AccountSheet() }
    }

    private func header(_ text: String) -> some View {
        Text(text)
            .font(Brand.Typeface.title(.headline))
            .foregroundStyle(Brand.Palette.wood)
            .textCase(nil)
    }

    private func footer(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(Brand.Palette.inkSoft)
    }

    private func askNotifications() {
        Task {
            let ok = await Notifier.authorize()
            notifDenied = !ok
            if !ok { store.settings.notifyCap = false; store.settings.notifyCraft = false; store.settings.notifyGarden = false }
        }
    }
}

/// Where the farm is kept and when it was last written, or what went wrong.
private struct SaveStatusRow: View {
    @Environment(GameStore.self) private var store
    var body: some View {
        let saves = store.saves
        let failed = saves.failure != nil
        HStack(spacing: 12) {
            Image(systemName: failed ? "exclamationmark.icloud.fill" : saves.location == .iCloud ? "checkmark.icloud.fill" : "internaldrive.fill")
                .font(.title3)
                .foregroundStyle(failed ? Brand.Palette.terracotta : Brand.Palette.moss)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(failed ? L("save.status.failed") : L(saves.location == .iCloud ? "save.status.icloud" : "save.status.device"))
                    .font(.subheadline.weight(.semibold))
                if let f = saves.failure {
                    Text(f).font(.caption).foregroundStyle(Brand.Palette.inkSoft).lineLimit(2)
                } else if let at = saves.lastSavedAt {
                    TimelineView(.periodic(from: .now, by: 10)) { _ in
                        Text(L("save.status.when", at.formatted(Date.RelativeFormatStyle(presentation: .named, locale: Locale(identifier: store.settings.language)))))
                            .font(.caption).foregroundStyle(Brand.Palette.inkSoft)
                    }
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// English / Español as two chunky tabs: the chosen one is moss with cream text, the other parchment with ink.
private struct LanguageChoice: View {
    @Binding var selection: String
    private let options = [("en", "English"), ("es", "Español")]
    var body: some View {
        HStack(spacing: 8) {
            ForEach(options, id: \.0) { code, name in
                let on = selection == code
                Button { selection = code } label: {
                    Text(name)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(on ? Brand.Palette.creamText : Brand.Palette.ink)
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(on ? Brand.Palette.moss : Brand.Palette.paperDeep.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(on ? Brand.Palette.goldLight : Brand.Palette.line.opacity(0.7), lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}

/// A switch in the game's materials: a moss track with a check when on, a wood track when off, cream knob.
/// Position, colour and the icon all change, so on/off never depends on colour alone.
struct GameToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 12) {
                configuration.label.foregroundStyle(Brand.Palette.ink)
                Spacer(minLength: 8)
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(configuration.isOn ? Brand.Palette.moss : Brand.Palette.woodLight.opacity(0.55))
                        .overlay(Capsule().strokeBorder(configuration.isOn ? Brand.Palette.goldLight : Brand.Palette.wood.opacity(0.6), lineWidth: 1.5))
                        .frame(width: 54, height: 32)
                    Circle()
                        .fill(Brand.Palette.card)
                        .overlay(Image(systemName: configuration.isOn ? "checkmark" : "xmark")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(configuration.isOn ? Brand.Palette.moss : Brand.Palette.inkSoft))
                        .frame(width: 26, height: 26)
                        .shadow(color: .black.opacity(0.25), radius: 1.5, y: 1)
                        .padding(3)
                }
                .animation(.spring(response: 0.25, dampingFraction: 0.8), value: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}
