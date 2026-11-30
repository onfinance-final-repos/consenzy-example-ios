// Privacy centre. Everything here goes to Consenzy through the SDK:
//   Your consents  one switch per notice purpose: on → `giveConsent` for that purpose; off → a confirmation with an
//                  optional reason → `withdrawConsent(id:reason:)` (withdrawing is as easy as giving, DPDP s.6(4))
//   Your rights    access, correction, erasure, grievance and nomination forms → `fileDataRequest(_:)` (ss.11-14)
//   My requests    `listDataRequests()`: type, channel (including the request that arrived on WhatsApp), due date,
//                  status; pull to refresh

import OnFinanceConsenzy
import SwiftUI

struct PrivacyView: View {
    let session: SignedInSession

    private struct PendingWithdrawal: Identifiable {
        let purposeName: String
        let consent: Consent
        var id: UUID { consent.id }
    }

    @EnvironmentObject private var state: AppState
    @State private var language: Language = .english
    @State private var notice: Notice?
    /// The active consent for each purpose id.
    @State private var active: [UUID: Consent] = [:]
    @State private var requests: [DataRequest] = []
    @State private var requestsError: String?
    @State private var isLoading = false
    @State private var busyPurpose: UUID?
    @State private var pendingWithdrawal: PendingWithdrawal?
    @State private var reason = ""
    @State private var showNotice = false
    @State private var openForm: RightsKind?
    @State private var errorMessage: String?

    private static let requestsAnchor = "my-requests"

    var body: some View {
        let brand = state.brand
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.cardGap) {
                    ScreenTitle(text: "Privacy")
                    headerCard(brand)
                    if let errorMessage {
                        ErrorMessage(text: errorMessage)
                    }
                    SectionTitle(text: "Your consents")
                    consentsCard(brand)
                    SectionTitle(text: "Your rights")
                    rightsCard(brand)
                    SectionTitle(text: "My requests")
                        .id(Self.requestsAnchor)
                    requestsCard
                }
                .padding(.horizontal, Metrics.sidePadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .onAppear { scrollToRequestsIfAsked(proxy) }
            .onChange(of: state.scrollPrivacyToRequests) { _ in scrollToRequestsIfAsked(proxy) }
        }
        .screenBackground()
        .toolbar(.hidden, for: .navigationBar)
        .task { await load() }
        .refreshable { await load() }
        .onChange(of: language) { _ in Task { await loadConsents() } }
        .alert(
            pendingWithdrawal.map { "Turn off \($0.purposeName)?" } ?? "",
            isPresented: Binding(get: { pendingWithdrawal != nil }, set: { if !$0 { pendingWithdrawal = nil } }),
            presenting: pendingWithdrawal
        ) { item in
            TextField("Reason (optional)", text: $reason)
            Button("Turn off", role: .destructive) { Task { await withdraw(item) } }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text(verbatim: "\(state.organization.name) will stop using your data for this. This is recorded in your consent history.")
        }
        .sheet(isPresented: $showNotice) {
            NoticeSheet(session: session, language: $language)
                .environmentObject(state)
        }
        .sheet(item: $openForm) { kind in
            RightsRequestSheet(kind: kind, session: session) {
                state.showToast("Request sent. We reply within 90 days.")
                Task { await loadRequests() }
            }
            .environmentObject(state)
        }
    }

    // MARK: Parts

    private func headerCard(_ brand: Brand) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                IconCircle(symbol: "checkmark.shield.fill", size: 44, brand: brand, background: Palette.surface)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Your data, your choice")
                        .font(AppFont.headline)
                        .foregroundColor(Palette.text)
                    if let notice {
                        Text(verbatim: "Notice v\(notice.version) · \(notice.language.endonym)")
                            .font(AppFont.caption)
                            .foregroundColor(Palette.secondaryText)
                    }
                }
            }
            Button("Read privacy notice") { showNotice = true }
                .buttonStyle(TextButtonStyle(brand: brand))
                .accessibilityIdentifier("read-privacy-notice")
        }
        .tintCard(brand)
    }

    private func consentsCard(_ brand: Brand) -> some View {
        VStack(spacing: 0) {
            if let notice {
                ForEach(Array(notice.purposes.enumerated()), id: \.element.id) { index, purpose in
                    if index > 0 { Hairline() }
                    consentRow(purpose, brand)
                }
            } else if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            } else {
                Text("The privacy notice could not be loaded. Pull down to try again.")
                    .font(AppFont.body)
                    .foregroundColor(Palette.secondaryText)
                    .padding(.vertical, 16)
            }
        }
        .padding(.horizontal, Metrics.cardPadding)
        .card(padding: 0)
    }

    private func consentRow(_ purpose: NoticePurpose, _ brand: Brand) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: purpose.name)
                    .font(AppFont.headline)
                    .foregroundColor(Palette.text)
                Text(verbatim: active[purpose.id].map { "On since \(DisplayDate.dayMonthYear($0.givenAt))" } ?? "Off")
                    .font(AppFont.caption)
                    .foregroundColor(Palette.secondaryText)
            }
            Spacer(minLength: 8)
            if busyPurpose == purpose.id {
                ProgressView()
                    .frame(width: 51, height: 31)
                    .accessibilityLabel("Saving")
            } else {
                Toggle(isOn: binding(for: purpose)) {
                    Text(verbatim: purpose.name)
                }
                .labelsHidden()
                .tint(brand.primary)
                .disabled(busyPurpose != nil)
                .accessibilityIdentifier("privacy-switch-\(purpose.code)")
            }
        }
        .padding(.vertical, 12)
    }

    private func rightsCard(_ brand: Brand) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(RightsKind.allCases.enumerated()), id: \.element) { index, kind in
                if index > 0 { Hairline(leadingInset: 48) }
                Button {
                    openForm = kind
                } label: {
                    HStack(spacing: 12) {
                        IconCircle(symbol: kind.symbol, size: 36, brand: brand)
                        Text(verbatim: kind.title)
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
                .buttonStyle(.plain)
                .accessibilityIdentifier(kind.testID)
            }
        }
        .padding(.horizontal, Metrics.cardPadding)
        .card(padding: 0)
    }

    private var requestsCard: some View {
        VStack(spacing: 0) {
            if let requestsError {
                Text(verbatim: requestsError)
                    .font(AppFont.body)
                    .foregroundColor(Palette.danger)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 16)
            } else if requests.isEmpty {
                Text(isLoading ? "Loading…" : "No requests yet.")
                    .font(AppFont.body)
                    .foregroundColor(Palette.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 16)
            }
            ForEach(Array(requests.enumerated()), id: \.element.id) { index, request in
                if index > 0 { Hairline() }
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: RequestDisplay.typeTitle(request.requestType))
                            .font(AppFont.headline)
                            .foregroundColor(Palette.text)
                        Text(verbatim: RequestDisplay.channelText(request.channel))
                            .font(AppFont.caption)
                            .foregroundColor(Palette.secondaryText)
                        Text(verbatim: "Reply due \(DisplayDate.dayMonthYear(request.dueAt))")
                            .font(AppFont.caption)
                            .foregroundColor(Palette.secondaryText)
                    }
                    Spacer(minLength: 8)
                    Pill(text: RequestDisplay.statusLabel(request.status), tone: RequestDisplay.statusTone(request.status))
                }
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("request-\(request.id.uuidString.lowercased())")
            }
        }
        .padding(.horizontal, Metrics.cardPadding)
        .card(padding: 0)
    }

    // MARK: Actions

    private func binding(for purpose: NoticePurpose) -> Binding<Bool> {
        Binding(
            get: { active[purpose.id] != nil },
            set: { isOn in
                if isOn {
                    Task { await turnOn(purpose) }
                } else if let consent = active[purpose.id] {
                    reason = ""
                    pendingWithdrawal = PendingWithdrawal(purposeName: purpose.name, consent: consent)
                }
            }
        )
    }

    private func scrollToRequestsIfAsked(_ proxy: ScrollViewProxy) {
        guard state.scrollPrivacyToRequests else { return }
        state.scrollPrivacyToRequests = false
        DispatchQueue.main.async {
            withAnimation { proxy.scrollTo(Self.requestsAnchor, anchor: .top) }
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        await loadConsents()
        await loadRequests()
    }

    /// `GET /v1/me/notice` for the purposes, and `GET /v1/me/consents?active_only=true` for which are on.
    private func loadConsents() async {
        do {
            notice = try await session.consent.currentNotice(language: language)
            let consents = try await session.consent.listConsents(activeOnly: true) // newest first
            active = Dictionary(consents.map { ($0.purposeId, $0) }, uniquingKeysWith: { newest, _ in newest })
            errorMessage = nil
        } catch {
            if Task.isCancelled { return }
            errorMessage = ErrorText.describe(error, firstName: state.firstName)
        }
    }

    /// `GET /v1/me/data-requests`, newest first, including requests the organisation recorded from other channels.
    private func loadRequests() async {
        do {
            requests = try await session.consent.listDataRequests()
            requestsError = nil
        } catch {
            if Task.isCancelled { return }
            requestsError = ErrorText.describe(error, firstName: state.firstName)
        }
    }

    /// `POST /v1/me/consents` for this one purpose.
    private func turnOn(_ purpose: NoticePurpose) async {
        guard let notice else { return }
        busyPurpose = purpose.id
        defer { busyPurpose = nil }
        do {
            _ = try await session.consent.giveConsent(noticeId: notice.id, purposeIds: [purpose.id])
        } catch {
            state.showToast(ErrorText.describe(error, firstName: state.firstName))
        }
        await loadConsents()
    }

    /// `POST /v1/me/consents/{id}/withdraw` with the optional reason. Not retried automatically by the SDK.
    private func withdraw(_ item: PendingWithdrawal) async {
        busyPurpose = item.consent.purposeId
        defer { busyPurpose = nil }
        do {
            _ = try await session.consent.withdrawConsent(id: item.consent.id, reason: reason)
        } catch {
            state.showToast(ErrorText.describe(error, firstName: state.firstName))
        }
        await loadConsents()
    }
}

/// The full privacy notice with the language control.
struct NoticeSheet: View {
    let session: SignedInSession
    @Binding var language: Language

    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var notice: Notice?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.cardGap) {
                    Picker("Language", selection: $language) {
                        Text(verbatim: Language.english.endonym).tag(Language.english)
                        Text(verbatim: Language.hindi.endonym).tag(Language.hindi)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("notice-language")

                    if let notice {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(verbatim: notice.title)
                                .font(AppFont.headline)
                                .foregroundColor(Palette.text)
                            Text(verbatim: notice.body)
                                .font(AppFont.body)
                                .foregroundColor(Palette.text)
                            Text(verbatim: "Notice v\(notice.version) · \(notice.language.endonym)")
                                .font(AppFont.caption)
                                .foregroundColor(Palette.secondaryText)
                        }
                        .card()
                        ForEach(notice.purposes) { purpose in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(verbatim: purpose.name)
                                    .font(AppFont.headline)
                                    .foregroundColor(Palette.text)
                                Text(verbatim: purpose.description)
                                    .font(AppFont.body)
                                    .foregroundColor(Palette.secondaryText)
                                if !purpose.dataCategories.isEmpty {
                                    FlowLayout(spacing: 6) {
                                        ForEach(purpose.dataCategories, id: \.self) { Chip(text: humanizedCategory($0)) }
                                    }
                                }
                                if let days = purpose.retentionDays {
                                    Text("Kept for \(days) days")
                                        .font(AppFont.caption)
                                        .foregroundColor(Palette.secondaryText)
                                }
                            }
                            .card()
                        }
                    } else if let errorMessage {
                        ErrorMessage(text: errorMessage)
                    } else {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, 32)
                    }
                }
                .padding(Metrics.sidePadding)
            }
            .screenBackground()
            .navigationTitle("Privacy notice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task(id: language) {
                do {
                    notice = try await session.consent.currentNotice(language: language)
                    errorMessage = nil
                } catch {
                    errorMessage = ErrorText.describe(error)
                }
            }
        }
        .tint(state.brand.primary)
    }
}
