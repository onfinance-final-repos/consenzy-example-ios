// "Your privacy choices": shown right after sign-in when the customer has never consented. The current notice in
// English or Hindi (`currentNotice(language:)`), one card per purpose with a switch that starts off (no pre-ticked
// boxes, DPDP s.6), and `giveConsent(noticeId:purposeIds:idempotencyKey:)` for only the purposes switched on.
// A minor signed in as themself sees why a parent or guardian must consent instead (DPDP s.9).

import OnFinanceConsenzy
import SwiftUI

struct FirstRunConsentView: View {
    let session: SignedInSession

    @EnvironmentObject private var state: AppState
    @State private var language: Language = .english
    @State private var notice: Notice?
    @State private var selected: Set<UUID> = []
    @State private var idempotencyKey = UUID().uuidString.lowercased()
    @State private var expanded = false
    @State private var isLoading = false
    @State private var isSaving = false
    @State private var errorMessage: String?
    /// The server refused the grant because this principal acts through a guardian (422).
    @State private var guardianRefused = false

    private var minorAsChild: Bool { state.isMinorSignedInAsChild || guardianRefused }
    private var isGuardian: Bool { session.actingAs == .guardian }
    private var selectedCount: Int { notice?.purposes.filter { selected.contains($0.id) }.count ?? 0 }

    var body: some View {
        let brand = state.brand
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.cardGap) {
                header(brand)
                languagePicker
                if let notice {
                    noticeCard(notice, brand)
                    if minorAsChild {
                        guardianWarning
                    } else {
                        ForEach(notice.purposes) { purpose in
                            purposeCard(purpose, brand)
                        }
                    }
                } else if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 32)
                        .accessibilityLabel("Loading notice")
                }
                if let errorMessage {
                    ErrorMessage(text: errorMessage)
                }
            }
            .padding(.horizontal, Metrics.sidePadding)
            .padding(.top, 24)
            .padding(.bottom, 16)
        }
        .safeAreaInset(edge: .bottom) { bottomBar(brand) }
        .screenBackground()
        .task(id: language) { await loadNotice() }
    }

    // MARK: Parts

    private func header(_ brand: Brand) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            IconCircle(symbol: "checkmark.shield.fill", size: 56, brand: brand)
            Text(verbatim: isGuardian ? "Privacy choices for \(state.firstName)" : "Your privacy choices")
                .font(AppFont.title)
                .foregroundColor(Palette.text)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: isGuardian
                 ? "You are giving consent as \(state.firstName)'s parent or guardian."
                 : "\(state.organization.name) asks before using your data.")
                .font(AppFont.body)
                .foregroundColor(Palette.secondaryText)
        }
    }

    private var languagePicker: some View {
        Picker("Language", selection: $language) {
            Text(verbatim: Language.english.endonym).tag(Language.english)
            Text(verbatim: Language.hindi.endonym).tag(Language.hindi)
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("notice-language")
    }

    private func noticeCard(_ notice: Notice, _ brand: Brand) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: notice.title)
                .font(AppFont.headline)
                .foregroundColor(Palette.text)
            Text(verbatim: notice.body)
                .font(AppFont.body)
                .foregroundColor(Palette.secondaryText)
                .lineLimit(expanded ? nil : 3)
            Button(expanded ? "Show less" : "Read full notice") {
                withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() }
            }
            .buttonStyle(TextButtonStyle(brand: brand))
            .accessibilityIdentifier("read-full-notice")
        }
        .card()
    }

    private func purposeCard(_ purpose: NoticePurpose, _ brand: Brand) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: purpose.name)
                        .font(AppFont.headline)
                        .foregroundColor(Palette.text)
                    Text(verbatim: purpose.description)
                        .font(AppFont.body)
                        .foregroundColor(Palette.secondaryText)
                }
                Spacer(minLength: 8)
                Toggle(isOn: binding(for: purpose.id)) {
                    Text(verbatim: purpose.name)
                }
                .labelsHidden()
                .tint(brand.primary)
                .disabled(isSaving)
                .accessibilityIdentifier("consent-switch-\(purpose.code)")
            }
            if !purpose.dataCategories.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(purpose.dataCategories, id: \.self) { category in
                        Chip(text: humanizedCategory(category))
                    }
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

    private var guardianWarning: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "person.2.fill")
                .font(.system(size: 17, weight: .semibold))
                .accessibilityHidden(true)
            Text(verbatim: ErrorText.guardianRequired(firstName: state.firstName))
                .font(AppFont.body)
        }
        .foregroundColor(Palette.warning)
        .padding(Metrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(Palette.warningBackground))
        .accessibilityIdentifier("guardian-required")
    }

    private func bottomBar(_ brand: Brand) -> some View {
        VStack(spacing: 4) {
            if minorAsChild {
                Button("Continue") { state.finishFirstRun() }
                    .buttonStyle(PrimaryButtonStyle(brand: brand))
                    .accessibilityIdentifier("continue")
            } else {
                Button {
                    Task { await allowSelected() }
                } label: {
                    if isSaving {
                        ProgressView().progressViewStyle(.circular).tint(.white)
                    } else {
                        Text("Allow selected (\(selectedCount))")
                    }
                }
                .buttonStyle(PrimaryButtonStyle(brand: brand))
                .disabled(selectedCount == 0 || isSaving || notice == nil)
                .accessibilityIdentifier("allow-selected")

                Button("Not now") { state.finishFirstRun() } // records nothing: no consent is the default
                    .buttonStyle(TextButtonStyle(brand: brand))
                    .disabled(isSaving)
                    .accessibilityIdentifier("not-now")

                Text("You can change this anytime in Privacy.")
                    .font(AppFont.caption)
                    .foregroundColor(Palette.secondaryText)
            }
        }
        .padding(.horizontal, Metrics.sidePadding)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(
            Palette.surface
                .overlay(alignment: .top) { Hairline() }
                .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: Actions

    private func binding(for id: UUID) -> Binding<Bool> {
        Binding(
            get: { selected.contains(id) },
            set: { isOn in
                if isOn { selected.insert(id) } else { selected.remove(id) }
                idempotencyKey = UUID().uuidString.lowercased() // a different grant gets a different key
            }
        )
    }

    /// `GET /v1/me/notice?language=…` (the server falls back to English). Switches survive a language change: the
    /// purposes are the same, only their text is translated.
    private func loadNotice() async {
        isLoading = true
        defer { isLoading = false }
        errorMessage = nil
        do {
            notice = try await session.consent.currentNotice(language: language)
        } catch {
            errorMessage = ErrorText.describe(error, firstName: state.firstName)
        }
    }

    /// `POST /v1/me/consents` for the purposes switched on, in the notice's order. Reusing `idempotencyKey` when the
    /// customer taps again after a failure means the server records the grant at most once.
    private func allowSelected() async {
        guard let notice else { return }
        isSaving = true
        defer { isSaving = false }
        errorMessage = nil
        let purposeIds = notice.purposes.map(\.id).filter { selected.contains($0) }
        do {
            _ = try await session.consent.giveConsent(noticeId: notice.id, purposeIds: purposeIds, idempotencyKey: idempotencyKey)
            state.finishFirstRun()
        } catch let error as ConsentAPIError where error.isGuardianRequired {
            guardianRefused = true
        } catch {
            errorMessage = ErrorText.describe(error, firstName: state.firstName)
        }
    }
}
