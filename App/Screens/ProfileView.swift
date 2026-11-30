// Profile: who is signed in, shortcuts to the Privacy centre, session details, and log out
// (`ConsentSession.logout()`, which revokes the cps_ token on the server).

import OnFinanceConsenzy
import SwiftUI

struct ProfileView: View {
    let session: SignedInSession

    @EnvironmentObject private var state: AppState
    @State private var isLoggingOut = false

    var body: some View {
        let brand = state.brand
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.cardGap) {
                ScreenTitle(text: "Profile")
                profileCard(brand)
                rowsCard(brand)
                Text(verbatim: "\(state.organization.name) · demo app · consents are recorded in Consenzy")
                    .font(AppFont.caption)
                    .foregroundColor(Palette.secondaryText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            }
            .padding(.horizontal, Metrics.sidePadding)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .toolbar(.hidden, for: .navigationBar)
    }

    private func profileCard(_ brand: Brand) -> some View {
        HStack(spacing: 16) {
            Avatar(initials: state.avatarInitials, size: 64, brand: brand)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: state.customer.map { Names.displayName(fromLabel: $0.label) } ?? session.externalRef)
                    .font(AppFont.headline)
                    .foregroundColor(Palette.text)
                Text(verbatim: session.externalRef)
                    .font(AppFont.caption)
                    .foregroundColor(Palette.secondaryText)
                if state.isGuardianSession {
                    Pill(text: "Guardian", tone: .warning)
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
        }
        .card()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("profile-card")
    }

    private func rowsCard(_ brand: Brand) -> some View {
        VStack(spacing: 0) {
            ProfileRow(symbol: "lock.shield", title: "Privacy centre", brand: brand) {
                state.selectedTab = .privacy
            }
            .accessibilityIdentifier("profile-privacy-centre")
            Hairline(leadingInset: 48)
            ProfileRow(symbol: "questionmark.circle", title: "Help and support", brand: brand) {
                state.scrollPrivacyToRequests = true
                state.selectedTab = .privacy
            }
            .accessibilityIdentifier("profile-help")
            Hairline(leadingInset: 48)
            NavigationLink {
                SessionDetailsView(session: session)
            } label: {
                ProfileRowLabel(symbol: "info.circle", title: "Session details", brand: brand)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile-session-details")
            Hairline(leadingInset: 48)
            Button {
                Task {
                    isLoggingOut = true
                    await state.signOut()
                    isLoggingOut = false
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Palette.danger)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Palette.dangerBackground))
                        .accessibilityHidden(true)
                    Text("Log out")
                        .font(AppFont.bodyStrong)
                        .foregroundColor(Palette.danger)
                    Spacer(minLength: 8)
                    if isLoggingOut { ProgressView() }
                }
                .padding(.vertical, 10)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isLoggingOut)
            .accessibilityIdentifier("profile-log-out")
        }
        .padding(.horizontal, Metrics.cardPadding)
        .card(padding: 0)
    }
}

private struct ProfileRow: View {
    let symbol: String
    let title: String
    let brand: Brand
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ProfileRowLabel(symbol: symbol, title: title, brand: brand)
        }
        .buttonStyle(.plain)
    }
}

private struct ProfileRowLabel: View {
    let symbol: String
    let title: String
    let brand: Brand

    var body: some View {
        HStack(spacing: 12) {
            IconCircle(symbol: symbol, size: 36, brand: brand)
            Text(verbatim: title)
                .font(AppFont.body)
                .foregroundColor(Palette.text)
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Palette.secondaryText)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 10)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

/// What the old developer home screen showed: backend mode and URL, who the session acts as, its capabilities and
/// expiry. `GET /v1/me` gives the live `acting_as` and capabilities.
struct SessionDetailsView: View {
    let session: SignedInSession

    @EnvironmentObject private var state: AppState
    @State private var profile: PrincipalProfile?
    @State private var errorMessage: String?

    private var capabilities: String {
        let list = profile.map { $0.capabilities.map(\.rawValue).sorted() } ?? session.grant.capabilities
        return list.isEmpty ? "none" : list.joined(separator: ", ")
    }

    private var expiry: String {
        ISO8601.parse(session.grant.expiresAt).map { DisplayDate.dayMonthYearTime($0) } ?? session.grant.expiresAt
    }

    var body: some View {
        List {
            Section("Backend") {
                FieldRow(label: "Mode", value: state.mode.title)
                FieldRow(label: "Session server URL",
                         value: state.mode == .inAppDemo ? "In-app (no network)" : session.client.serverURL.absoluteString)
                FieldRow(label: "Consenzy API (base_url)", value: session.grant.baseURL)
                FieldRow(label: "Server mode", value: session.grant.mode)
            }
            Section("Session") {
                FieldRow(label: "Customer (external_ref)", value: session.externalRef)
                FieldRow(label: "Acting as", value: profile?.actingAs.rawValue ?? session.grant.actingAs)
                FieldRow(label: "Capabilities", value: capabilities)
                FieldRow(label: "Session expires", value: expiry)
                if profile?.requiresGuardianSession == true {
                    Label("This customer acts through a guardian: consent needs a guardian session.", systemImage: "person.2")
                        .font(AppFont.caption)
                        .foregroundColor(Palette.warning)
                }
            }
            if let errorMessage {
                Section { ErrorMessage(text: errorMessage) }
            }
        }
        .navigationTitle("Session details")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            do {
                profile = try await session.consent.me() // GET /v1/me: acting_as and capabilities
            } catch {
                if Task.isCancelled { return }
                errorMessage = ErrorText.describe(error)
            }
        }
    }
}
