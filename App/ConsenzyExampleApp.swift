import SwiftUI

@main
struct ConsenzyExampleApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
                .preferredColorScheme(.light) // the design defines light colours only
        }
    }
}

/// Sign-in (no tab bar) → first-run consent when the customer has never consented → the tabs.
struct RootView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        ZStack(alignment: .bottom) {
            if let session = state.signedIn {
                if state.showFirstRun {
                    FirstRunConsentView(session: session)
                        .id(session.grant.token)
                } else {
                    MainTabView(session: session)
                        .id(session.grant.token) // fresh screen state for every sign-in
                }
            } else {
                SignInView()
            }

            if let toast = state.toast {
                ToastView(message: toast.message)
                    .padding(.bottom, state.signedIn != nil && !state.showFirstRun ? 64 : 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .id(toast.id)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: state.toast)
    }
}
