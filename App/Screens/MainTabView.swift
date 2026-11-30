// The four tabs after sign-in: Home, Offers, Privacy, Profile. Active tab in the organisation's primary colour,
// inactive ones in the secondary text colour.

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct MainTabView: View {
    let session: SignedInSession
    @EnvironmentObject private var state: AppState

    init(session: SignedInSession) {
        self.session = session
        Self.styleTabBar()
    }

    var body: some View {
        TabView(selection: $state.selectedTab) {
            NavigationStack { HomeView(session: session) }
                .tabItem { Label("Home", systemImage: "house.fill").accessibilityIdentifier("tab-home") }
                .tag(AppTab.home)

            NavigationStack { OffersView(session: session) }
                .tabItem { Label("Offers", systemImage: "gift.fill").accessibilityIdentifier("tab-offers") }
                .tag(AppTab.offers)

            NavigationStack { PrivacyView(session: session) }
                .tabItem { Label("Privacy", systemImage: "lock.shield.fill").accessibilityIdentifier("tab-privacy") }
                .tag(AppTab.privacy)

            NavigationStack { ProfileView(session: session) }
                .tabItem { Label("Profile", systemImage: "person.crop.circle.fill").accessibilityIdentifier("tab-profile") }
                .tag(AppTab.profile)
        }
        .tint(state.brand.primary)
    }

    /// White tab bar with secondary-colour inactive items; the selected item takes the `.tint` above.
    private static func styleTabBar() {
        #if canImport(UIKit)
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = .white
        let inactive = UIColor(Palette.secondaryText)
        for item in [appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance, appearance.compactInlineLayoutAppearance] {
            item.normal.iconColor = inactive
            item.normal.titleTextAttributes = [.foregroundColor: inactive]
        }
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
        #endif
    }
}
