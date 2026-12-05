import SwiftUI
import MossvaleEngine

@main
struct MossvaleApp: App {
    @State private var store = GameStore()
    @State private var wasActive = false
    @Environment(\.scenePhase) private var phase

    init() {
        // Serif titles in cream over the teal board backdrop; transparent bars so the backdrop shows through.
        let cream = UIColor(Brand.Palette.creamText)
        func serif(_ style: UIFont.TextStyle, _ weight: UIFont.Weight) -> UIFont {
            let base = UIFont.preferredFont(forTextStyle: style)
            let d = base.fontDescriptor.withDesign(.serif)?.addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: weight]]) ?? base.fontDescriptor
            return UIFont(descriptor: d, size: 0)
        }
        let a = UINavigationBarAppearance()
        a.configureWithTransparentBackground()
        a.largeTitleTextAttributes = [.font: serif(.largeTitle, .bold), .foregroundColor: cream]
        a.titleTextAttributes = [.font: serif(.headline, .bold), .foregroundColor: cream]
        UINavigationBar.appearance().standardAppearance = a
        UINavigationBar.appearance().scrollEdgeAppearance = a
        UINavigationBar.appearance().compactAppearance = a
        UINavigationBar.appearance().tintColor = UIColor(Brand.Palette.goldLight)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-MVAnimatorGallery") { AnimatorGallery() } else { RootView() }
                #else
                RootView()
                #endif
            }
                .environment(store)
                .environment(\.locale, Locale(identifier: store.settings.language))
                .preferredColorScheme(.light)
                .tint(Brand.Palette.moss)
        }
        .onChange(of: phase, initial: true) { _, p in
            switch p {
            case .active:
                wasActive = true
                store.becameActive()
            case .background where wasActive:
                wasActive = false
                store.resignedActive()
            default: break
            }
        }
    }
}

struct RootView: View {
    @Environment(GameStore.self) private var store
    @State private var showWelcome = true

    var body: some View {
        @Bindable var store = store
        Group {
            if let problem = store.saveProblem {
                SaveProblemView(problem: problem)
            } else if store.hasGame {
                MainTabs()
            } else if showWelcome {
                WelcomeView { showWelcome = false }
            } else {
                OnboardingView()
            }
        }
        .id(store.settings.language)   // re-render all copy when the language changes
        .task { ToastWindow.install(store); store.announceRecovery() }
        .onChange(of: store.settings.language) { _, _ in store.writeWidgetSnapshot(force: true) }
        .onOpenURL { url in
            if url.scheme == "mossvale", url.host == "farm-status" {
                store.openFarmSummary()
            }
        }
        .sheet(isPresented: Binding(get: { store.awaySummary != nil }, set: { if !$0 { store.awaySummary = nil } }),
               onDismiss: {
                   if let g = store.completeAfterSummary {
                       store.completeAfterSummary = nil
                       store.completeGoal(g)
                   }
                   if let next = store.awayNextStep {
                       store.awayNextStep = nil
                       store.perform(next)
                   }
               }) {
            if let s = store.awaySummary { AwaySummarySheet(summary: s) }
        }
        .fullScreenCover(item: Binding(get: { store.restorationMoment.map(IDWrap.init) }, set: { store.restorationMoment = $0?.id })) { w in
            RestorationMomentView(buildingID: w.id)
        }
    }
}

struct IDWrap: Identifiable { let id: String }

struct MainTabs: View {
    @Environment(GameStore.self) private var store
    var body: some View {
        @Bindable var store = store
        TabView(selection: $store.tab) {
            FarmView().gameTab(.farm)
            ValleyMapView().gameTab(.valley)
            VillagersView().gameTab(.villagers)
        }
        .overlay(alignment: .bottom) { GameTabBar().coachTarget("tabs") }
        .onAppear { store.feedback.setMusic(Feedback.track(for: store.tab)) }
        .onChange(of: store.tab) { _, t in store.feedback.setMusic(Feedback.track(for: t)) }
        .overlay { CoachOverlay() }
        .sheet(isPresented: $store.showPaywall) { PaywallView() }
        .sheet(isPresented: $store.showGemShop) { GemShopView() }
        .sheet(isPresented: $store.goalSheetOpen) { GoalSheet() }
        .sheet(item: $store.finishOffer) { offer in FinishNowSheet(offer: offer).presentationDetents([.height(330)]).presentationBackground(Brand.Palette.sheet) }
        .sheet(isPresented: $store.showSettings) { SettingsView() }
        .sheet(isPresented: $store.showValley) { ValleySheet() }
        .fullScreenCover(item: $store.castTrip) { trip in CastView(trip: trip) }
        // Buildings open from anywhere: the farm's next-building teaser, the valley map, goals and suggestions.
        .sheet(item: Binding(get: { store.farmSheetOpen ? nil : store.selectedBuilding.map(IDWrap.init) }, set: { store.selectedBuilding = $0?.id })) { w in
            BuildingSheet(buildingID: w.id)
        }
        .sheet(item: $store.rewardMoment) { m in RewardMomentView(moment: m).presentationDetents([.large]) }
        .sheet(item: $store.giftMoment) { g in GiftMomentView(gift: g).presentationDetents([.large]) }
    }
}

extension View {
    /// A tab page under the custom wooden bar: hides the system bar and reserves room so the
    /// last rows of every scroll view can be scrolled above the bar.
    func gameTab(_ tab: AppTab) -> some View {
        self
            .toolbar(.hidden, for: .tabBar)
            // Inherited by every scroll view in the tab (also pushed screens), so content clears the bar.
            .contentMargins(.bottom, GameTabBar.height + 16, for: .scrollContent)
            .contentMargins(.bottom, GameTabBar.height, for: .scrollIndicators)
            .tag(tab)
    }
}

/// Wooden tab bar with painted icons; the selected tab sits in a gold frame.
struct GameTabBar: View {
    /// Height of the bar above the home indicator (icon + label + padding).
    static let height: CGFloat = 84
    @Environment(GameStore.self) private var store
    @Namespace private var ns
    private let tabs: [(AppTab, String, String, String)] = [
        (.farm, "tab.farm", "bed_grown", "house.lodge"),
        (.valley, "tab.valley", "ui_tab_valley", "map"), (.villagers, "tab.villagers", "ui_tab_villagers", "person.2"),
    ]
    /// Gifts waiting (Villagers), new activities, recipes, gear and talent points (Crafts), buildings ready (Valley).
    private func badge(_ tab: AppTab) -> Int? {
        guard let s = store.state else { return nil }
        switch tab {
        case .villagers: return s.gifts.count
        case .skills: return store.newCount(recipes: false, s) + store.newCount(recipes: true, s) + store.newGearCount(s) + (store.engine.talentPointsAvailable(s) > 0 ? 1 : 0)
        case .valley: return store.content.buildings.filter { store.engine.isBuildingAvailable($0, s) && store.engine.canRestore($0, s) }.count
        case .farm: return nil
        }
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(tabs, id: \.0) { tab, key, icon, symbol in
                let selected = store.tab == tab
                Button {
                    store.tab = tab
                    store.feedback.play(.tap)
                } label: {
                    VStack(spacing: 2) {
                        GameIcon(name: icon, fallback: symbol, size: 38, tint: Brand.Palette.goldLight)
                            .scaleEffect(selected ? 1.08 : 0.94)
                            .saturation(selected ? 1 : 0.75)
                            // The picked tab's icon jumps and lands with a squash.
                            .keyframeAnimator(initialValue: CGFloat(0), trigger: selected) { v, y in
                                v.offset(y: min(0, y)).scaleEffect(x: 1 + max(0, y) / 40, y: 1 - max(0, y) / 40, anchor: .bottom)
                            } keyframes: { _ in
                                CubicKeyframe(selected ? -12 : 0, duration: 0.16)
                                CubicKeyframe(selected ? 4 : 0, duration: 0.12)
                                SpringKeyframe(0, duration: 0.3, spring: .bouncy)
                            }
                            .overlay(alignment: .topTrailing) {
                                // gifts waiting with a villager
                                if let n = badge(tab), n > 0 {
                                    Text("\(n)").font(.caption2.weight(.heavy)).foregroundStyle(.white)
                                        .frame(minWidth: 18, minHeight: 18)
                                        .background(Circle().fill(Brand.Palette.terracotta))
                                        .overlay(Circle().strokeBorder(Brand.Palette.goldLight, lineWidth: 1.5))
                                        .offset(x: 6, y: -2)
                                        .pop(on: n, scale: 1.5)
                                        .transition(.scale(scale: 0.2).combined(with: .opacity))
                                        .accessibilityHidden(true)
                                }
                            }
                        Text(L(key)).font(.caption2.weight(.bold)).foregroundStyle(selected ? Brand.Palette.goldLight : Brand.Palette.creamText.opacity(0.85))
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 6)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(LinearGradient(colors: [Brand.Palette.woodLight.opacity(0.9), Brand.Palette.wood], startPoint: .top, endPoint: .bottom))
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Brand.Palette.goldLight, lineWidth: 1.5))
                                .matchedGeometryEffect(id: "tabFrame", in: ns)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L(key))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .animation(.spring(response: 0.36, dampingFraction: 0.74), value: store.tab)
        .padding(6)
        .background(
            Rectangle()
                .fill(LinearGradient(colors: [Brand.Palette.wood, Brand.Palette.woodDark], startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .top) { Rectangle().fill(Brand.Palette.gold.opacity(0.8)).frame(height: 1.5) }
                .ignoresSafeArea(edges: .bottom)
                .shadow(color: .black.opacity(0.4), radius: 6, y: -2)
        )
    }
}

#if DEBUG
/// Debug aid (launch argument `-MVAnimatorGallery`): every skill's activity vignette at once,
/// including skills that are still locked in the current save.
struct AnimatorGallery: View {
    @Environment(GameStore.self) private var store
    private let skills = ["farming", "fishing", "foraging", "woodcutting", "mining", "cooking", "crafting", "husbandry"]
    var body: some View {
        ZStack {
            BoardBackground()
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 28) {
                ForEach(skills, id: \.self) { sk in
                    if let a = store.content.activitiesBySkill[sk]?.first {
                        VStack(spacing: 4) {
                            ActionAnimator(activity: a, start: .now, duration: 3, completed: 0, size: 110)
                                .padding(.trailing, 22)
                            Text(sk).font(.caption).foregroundStyle(Brand.Palette.creamText)
                        }
                    }
                }
            }
            .padding()
        }
    }
}
#endif
