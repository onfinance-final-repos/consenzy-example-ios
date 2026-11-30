import Foundation
import OnFinanceConsenzy

/// Which backend the app talks to.
enum BackendMode: String, CaseIterable, Identifiable {
    /// Zero setup: an in-memory fake answers over a fake HTTP transport (see App/Demo).
    case inAppDemo
    /// The example session server (demo or live mode), e.g. `http://localhost:8787` from the simulator.
    case sessionServer

    var id: String { rawValue }

    var title: String {
        switch self {
        case .inAppDemo: return "In-app demo"
        case .sessionServer: return "Session server"
        }
    }
}

/// The four tabs after sign-in.
enum AppTab: Hashable {
    case home, offers, privacy, profile
}

/// A short message shown at the bottom of the screen for a couple of seconds.
struct Toast: Identifiable, Equatable {
    let id = UUID()
    let message: String
}

@MainActor
final class AppState: ObservableObject {
    /// Set in Developer settings on the sign-in screen. Defaults to `.sessionServer` when a session server URL was
    /// configured at build time (Info.plist `ConsenzySessionServerURL`) or as a launch argument, else `.inAppDemo`.
    @Published var mode: BackendMode = .inAppDemo
    @Published var sessionServerURL = AppConfig.localSessionServerURL
    /// Bumped by Developer settings' Connect, so the sign-in screen reloads even when nothing changed.
    @Published var connectionAttempt = 0
    /// Branding for the connected organisation (`GET /organization`), "Demo Bank" until it loads or if it fails.
    @Published private(set) var organization: Organization = .fallback
    @Published private(set) var signedIn: SignedInSession?
    /// The demo customer picked on the sign-in screen (label, external_ref, minor flag).
    @Published private(set) var customer: DemoCustomer?
    /// The first-run "Your privacy choices" screen, shown after sign-in when the principal has no consents at all.
    @Published private(set) var showFirstRun = false
    @Published var selectedTab: AppTab = .home
    /// Profile → "Help and support" asks the Privacy tab to scroll to "My requests".
    @Published var scrollPrivacyToRequests = false
    @Published private(set) var toast: Toast?

    private let demoBackend: DemoBackend

    /// - Parameters:
    ///   - configuredSessionServerURL: a default session server URL from the build; nil means in-app demo.
    ///   - demoBackend: the in-memory backend for in-app demo mode (tests pass their own).
    init(
        configuredSessionServerURL: String? = AppConfig.configuredSessionServerURL(),
        demoBackend: DemoBackend = .shared
    ) {
        self.demoBackend = demoBackend
        if let configuredSessionServerURL {
            mode = .sessionServer
            sessionServerURL = configuredSessionServerURL
        }
    }

    // MARK: Derived

    var brand: Brand { organization.brand }
    var firstName: String { customer.map { Names.firstName(fromLabel: $0.label) } ?? "" }
    var avatarInitials: String { customer.map { Names.avatarInitials(fromLabel: $0.label) } ?? "?" }
    var isGuardianSession: Bool { signedIn?.actingAs == .guardian }
    /// A minor signed in as themself: only a parent or guardian may consent for them (DPDP s.9).
    var isMinorSignedInAsChild: Bool { customer?.actsThroughGuardian == true && signedIn?.actingAs == .dataPrincipal }
    /// Changes whenever the sign-in screen should reload customers and branding.
    var connectionKey: String { "\(mode.rawValue)|\(sessionServerURL)|\(connectionAttempt)" }

    // MARK: Backend

    /// The client for the selected backend. In demo mode its `URLSession` is the in-app fake transport.
    func makeClient() throws -> SessionServerClient {
        switch mode {
        case .inAppDemo:
            return SessionServerClient(serverURL: demoBackend.baseURL, urlSession: demoBackend.makeURLSession())
        case .sessionServer:
            let trimmed = sessionServerURL.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let url = URL(string: trimmed), url.scheme == "http" || url.scheme == "https", url.host != nil else {
                throw SessionServerError(status: 0, detail: "Enter a session server URL such as http://localhost:8787")
            }
            return SessionServerClient(serverURL: url, urlSession: URLSession(configuration: .ephemeral))
        }
    }

    /// `GET /organization` for the branding; "Demo Bank" if it fails.
    func loadOrganization() async {
        let key = connectionKey
        let loaded: Organization
        do {
            loaded = try await makeClient().organization()
        } catch {
            loaded = .fallback
        }
        guard key == connectionKey else { return } // the backend changed meanwhile
        organization = loaded
    }

    // MARK: Session

    /// Mints a session through the backend, then decides whether to show the first-run consent screen: only when
    /// `listConsents()` (all statuses) is empty for this principal.
    func signIn(customer: DemoCustomer, actingAs: ActingAs) async throws {
        let session = try await ConsentSessionFactory.make(client: try makeClient(), externalRef: customer.externalRef, actingAs: actingAs)
        let history = try? await session.consent.listConsents()
        self.customer = customer
        selectedTab = .home
        scrollPrivacyToRequests = false
        showFirstRun = history?.isEmpty ?? false
        signedIn = session
    }

    /// Leaves the first-run screen for the tabs (after "Allow selected", "Not now" or "Continue").
    func finishFirstRun() {
        showFirstRun = false
    }

    /// Revokes the `cps_` token server-side (`POST /v1/me/logout`) and goes back to sign-in.
    func signOut() async {
        if let session = signedIn?.consent {
            try? await session.logout()
        }
        signedIn = nil
        customer = nil
        showFirstRun = false
        selectedTab = .home
        toast = nil
    }

    // MARK: Toast

    func showToast(_ message: String) {
        let next = Toast(message: message)
        toast = next
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if self?.toast?.id == next.id { self?.toast = nil }
        }
    }
}
