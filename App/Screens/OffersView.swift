// Offers: personalised offers use the customer's data for the `marketing` purpose, so the tab asks the backend first
// (`POST /consent-check`, on open and on pull to refresh) and shows offers only when the answer is `allowed`. Any
// error fails closed. "Turn on offers" records consent for `marketing` only, then checks again.

import OnFinanceConsenzy
import SwiftUI

struct OffersView: View {
    let session: SignedInSession

    private enum Phase: Equatable {
        case loading
        case allowed(ledgerHash: String?)
        case notAllowed
        case failed
    }

    @EnvironmentObject private var state: AppState
    @State private var phase: Phase = .loading
    @State private var isTurningOn = false

    var body: some View {
        let brand = state.brand
        let content = BankingContent.of(state.organization.reType, firstName: state.firstName)
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.cardGap) {
                ScreenTitle(text: "Offers")
                switch phase {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                        .accessibilityLabel("Checking your consent")
                case .allowed(let ledgerHash):
                    ForEach(Array(content.offers.enumerated()), id: \.element) { index, offer in
                        offerCard(offer, index: index, brand: brand)
                    }
                    Text(verbatim: evidenceCaption(ledgerHash))
                        .font(AppFont.caption)
                        .foregroundColor(Palette.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                        .accessibilityIdentifier("offers-evidence")
                case .notAllowed:
                    lockedState(brand)
                case .failed:
                    Text("Could not check your consent. Offers stay off.")
                        .font(AppFont.body)
                        .foregroundColor(Palette.danger)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .multilineTextAlignment(.center)
                        .padding(.top, 60)
                        .accessibilityIdentifier("offers-error")
                }
            }
            .padding(.horizontal, Metrics.sidePadding)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .toolbar(.hidden, for: .navigationBar)
        .task { await check() }
        .refreshable { await check() }
    }

    // MARK: Parts

    private func offerCard(_ offer: Offer, index: Int, brand: Brand) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: offer.symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(brand.primary)
                .frame(width: 48, height: 48)
                .background(RoundedRectangle(cornerRadius: Metrics.buttonRadius, style: .continuous).fill(brand.tint))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: offer.title)
                    .font(AppFont.headline)
                    .foregroundColor(Palette.text)
                Text(verbatim: offer.text)
                    .font(AppFont.body)
                    .foregroundColor(Palette.secondaryText)
                Button("View offer") { state.showToast("Demo only: \(offer.title)") }
                    .buttonStyle(TextButtonStyle(brand: brand))
                    .accessibilityIdentifier("view-offer-\(index)")
            }
        }
        .card()
    }

    private func lockedState(_ brand: Brand) -> some View {
        VStack(spacing: 12) {
            IconCircle(symbol: "lock.fill", size: 72, brand: brand)
            Text("Personalised offers are off")
                .font(AppFont.headline)
                .foregroundColor(Palette.text)
            Text("We use your data for offers only if you agree (DPDP Act s.6). You can turn this off again anytime.")
                .font(AppFont.body)
                .foregroundColor(Palette.secondaryText)
                .multilineTextAlignment(.center)
            Button {
                Task { await turnOn() }
            } label: {
                if isTurningOn {
                    ProgressView().progressViewStyle(.circular).tint(.white)
                } else {
                    Text("Turn on offers")
                }
            }
            .buttonStyle(PrimaryButtonStyle(brand: brand))
            .disabled(isTurningOn)
            .padding(.top, 8)
            .accessibilityIdentifier("turn-on-offers")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
    }

    private func evidenceCaption(_ ledgerHash: String?) -> String {
        guard let ledgerHash, !ledgerHash.isEmpty else { return "Personalised with your consent" }
        return "Personalised with your consent · ledger \(ledgerHash.prefix(10))…"
    }

    // MARK: Actions

    /// Keeps showing the previous answer while a re-check is in flight; an error fails closed.
    private func check() async {
        do {
            let result = try await MarketingConsent.check(session)
            phase = result.allowed ? .allowed(ledgerHash: result.ledgerHash) : .notAllowed
        } catch {
            if Task.isCancelled { return } // the tab was left mid-check; it checks again when shown
            phase = .failed
        }
    }

    private func turnOn() async {
        isTurningOn = true
        defer { isTurningOn = false }
        do {
            try await MarketingConsent.turnOn(session)
            await check()
        } catch {
            state.showToast(ErrorText.describe(error, firstName: state.firstName))
        }
    }
}
