import SwiftUI
import MossvaleEngine

struct SettingsView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var notifDenied = false

    var body: some View {
        @Bindable var settings = store.settings
        NavigationStack {
            Form {
                Section(L("set.language")) {
                    Picker(L("set.language"), selection: $settings.language) {
                        Text("English").tag("en")
                        Text("Español").tag("es")
                    }
                    .pickerStyle(.segmented)
                }
                Section(L("set.sound")) {
                    Toggle(L("set.ambient"), isOn: $settings.ambientSound)
                        .onChange(of: settings.ambientSound) { _, on in on ? store.feedback.setAmbient(store.currentZone) : store.feedback.setAmbient(nil) }
                    Toggle(L("set.ui"), isOn: $settings.uiSounds)
                    Toggle(L("set.haptics"), isOn: $settings.haptics)
                    Text(L("set.motion")).font(.caption).foregroundStyle(.secondary)
                }
                Section(L("set.notifications")) {
                    Toggle(L("set.notif.cap"), isOn: $settings.notifyCap)
                    Toggle(L("set.notif.craft"), isOn: $settings.notifyCraft)
                    if notifDenied { Text(L("set.notif.denied")).font(.caption).foregroundStyle(.secondary) }
                }
                .onChange(of: settings.notifyCap) { _, on in if on { askNotifications() } }
                .onChange(of: settings.notifyCraft) { _, on in if on { askNotifications() } }
                Section {
                    Toggle(L("set.icloud"), isOn: $settings.iCloudBackup)
                } footer: { Text(L("set.icloud.sub")) }
                if let s = store.state {
                    Section(L("set.wardrobe")) {
                        let owned = store.content.cosmetics.filter { s.cosmetics.contains($0.id) || store.purchases.ownedCosmetics.contains($0.id) }
                        Picker(L("set.wardrobe"), selection: Binding(get: { s.equippedCosmetic ?? "" }, set: { store.equip(cosmetic: $0.isEmpty ? nil : $0) })) {
                            Text(L("set.none")).tag("")
                            ForEach(owned) { c in Text(store.t(c.name)).tag(c.id) }
                        }
                        Picker(L("set.companion"), selection: Binding(get: { s.activePet ?? "" }, set: { store.choose(pet: $0.isEmpty ? nil : $0) })) {
                            Text(L("set.none")).tag("")
                            ForEach(store.content.pets.filter { s.pets.contains($0.id) }) { p in Text(store.t(p.name)).tag(p.id) }
                        }
                    }
                }
                Section(L("set.purchases")) {
                    Button(L("pro.name")) { dismiss(); store.showPaywall = true }
                    Button(L("pro.restore")) { Task { await store.purchases.restore() } }
                }
                Section(L("set.about")) {
                    Text(L("set.version", Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"))
                    Text(L("set.content", store.content.contentVersion))
                }
            }
            .scrollContentBackground(.hidden)
            .background(PaperBackground())
            .navigationTitle(L("set.title"))
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(L("done")) { dismiss() } } }
        }
    }

    private func askNotifications() {
        Task {
            let ok = await Notifier.authorize()
            notifDenied = !ok
            if !ok { store.settings.notifyCap = false; store.settings.notifyCraft = false }
        }
    }
}
