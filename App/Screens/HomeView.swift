// Home: greeting, the hero balance, quick actions, an offers nudge while marketing consent is off, and recent
// activity. The banking content is fake (App/Model/BankingContent.swift). The nudge asks the backend's consent check
// (`POST /consent-check` for `marketing`) and "Turn on" records consent for that one purpose with `giveConsent`.

import OnFinanceConsenzy
import SwiftUI

struct HomeView: View {
    let session: SignedInSession

    @EnvironmentObject private var state: AppState
    @State private var hideAmount = false
    /// nil until the check answers, and after a failed check (the nudge stays hidden).
    @State private var marketingAllowed: Bool?
    @State private var isTurningOn = false

    var body: some View {
        let brand = state.brand
        let content = BankingContent.of(state.organization.reType, firstName: state.firstName)
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.cardGap) {
                topBar(brand)
                if state.isGuardianSession {
                    guardianBanner(brand)
                }
                HeroCard(content: content, brand: brand, hidden: $hideAmount)
                quickActions(content, brand)
                if marketingAllowed == false {
                    offersNudge(brand)
                }
                SectionTitle(text: "Recent activity")
                activityCard(content, brand)
            }
            .padding(.horizontal, Metrics.sidePadding)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .toolbar(.hidden, for: .navigationBar)
        .task { await checkMarketing() }
        .refreshable { await checkMarketing() }
    }

    // MARK: Parts

    private func topBar(_ brand: Brand) -> some View {
        HStack(spacing: 12) {
            Avatar(initials: state.avatarInitials, size: 40, brand: brand)
            Text(verbatim: "\(Names.greeting(hour: Calendar.current.component(.hour, from: Date()))), \(state.firstName)")
                .font(AppFont.headline)
                .foregroundColor(Palette.text)
                .lineLimit(1)
                .accessibilityIdentifier("greeting")
            Spacer(minLength: 8)
            Button {
                state.showToast("Demo only: Notifications")
            } label: {
                Image(systemName: "bell")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Palette.text)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Notifications")
            .accessibilityIdentifier("notifications")
        }
    }

    private func guardianBanner(_ brand: Brand) -> some View {
        Label {
            Text(verbatim: "Managing \(state.firstName)'s account as guardian")
        } icon: {
            Image(systemName: "person.2.fill")
        }
        .font(AppFont.label)
        .foregroundColor(brand.primary)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Metrics.buttonRadius, style: .continuous).fill(brand.tint))
        .accessibilityIdentifier("guardian-banner")
    }

    private func quickActions(_ content: BankingContent, _ brand: Brand) -> some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(Array(content.actions.enumerated()), id: \.element) { index, action in
                Button {
                    state.showToast("Demo only: \(action.title)")
                } label: {
                    VStack(spacing: 8) {
                        IconCircle(symbol: action.symbol, size: 52, brand: brand)
                        Text(verbatim: action.title)
                            .font(AppFont.caption)
                            .foregroundColor(Palette.text)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("quick-action-\(index)")
            }
        }
        .padding(.vertical, 8)
    }

    private func offersNudge(_ brand: Brand) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IconCircle(symbol: "sparkles", size: 40, brand: brand, background: Palette.surface)
            VStack(alignment: .leading, spacing: 4) {
                Text("Offers picked for you")
                    .font(AppFont.headline)
                    .foregroundColor(Palette.text)
                Text("Turn on marketing messages to see personalised offers.")
                    .font(AppFont.body)
                    .foregroundColor(Palette.secondaryText)
                Button {
                    Task { await turnOnMarketing() }
                } label: {
                    if isTurningOn {
                        ProgressView().progressViewStyle(.circular).tint(.white)
                    } else {
                        Text("Turn on")
                    }
                }
                .buttonStyle(CompactPrimaryButtonStyle(brand: brand))
                .disabled(isTurningOn)
                .padding(.top, 6)
                .accessibilityIdentifier("nudge-turn-on")
            }
        }
        .tintCard(brand)
        .accessibilityIdentifier("offers-nudge")
    }

    private func activityCard(_ content: BankingContent, _ brand: Brand) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(content.activity.enumerated()), id: \.offset) { index, item in
                if index > 0 { Hairline(leadingInset: 48) }
                HStack(spacing: 12) {
                    IconCircle(symbol: item.symbol, size: 36, brand: brand)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: item.title)
                            .font(AppFont.body)
                            .foregroundColor(Palette.text)
                        Text(verbatim: item.when)
                            .font(AppFont.caption)
                            .foregroundColor(Palette.secondaryText)
                    }
                    Spacer(minLength: 8)
                    if let amount = item.amountText {
                        Text(verbatim: amount)
                            .font(AppFont.bodyStrong)
                            .foregroundColor(item.isCredit ? Palette.success : Palette.text)
                            .multilineTextAlignment(.trailing)
                    }
                }
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, Metrics.cardPadding)
        .card(padding: 0)
    }

    // MARK: Actions

    /// Fail closed: an error leaves `marketingAllowed` nil, so no nudge and no personalised offers.
    private func checkMarketing() async {
        do {
            marketingAllowed = try await MarketingConsent.check(session).allowed
        } catch {
            if Task.isCancelled { return }
            marketingAllowed = nil
        }
    }

    private func turnOnMarketing() async {
        isTurningOn = true
        defer { isTurningOn = false }
        do {
            try await MarketingConsent.turnOn(session)
            await checkMarketing()
        } catch {
            state.showToast(ErrorText.describe(error, firstName: state.firstName))
        }
    }
}

/// The hero card: primary background, two translucent circles top-right, label, amount with show/hide, sub-line.
struct HeroCard: View {
    let content: BankingContent
    let brand: Brand
    @Binding var hidden: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center) {
                Text(verbatim: content.heroLabel)
                    .font(AppFont.label)
                    .foregroundColor(.white.opacity(0.8))
                Spacer(minLength: 8)
                Button {
                    hidden.toggle()
                } label: {
                    Image(systemName: hidden ? "eye.slash" : "eye")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 44, height: 44)
                }
                .padding(.vertical, -10)
                .accessibilityLabel(hidden ? "Show amount" : "Hide amount")
                .accessibilityIdentifier("toggle-amount")
            }
            Text(verbatim: hidden ? "••••••" : content.heroAmount)
                .font(AppFont.display)
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.5) // crore amounts stay on one line on an iPhone SE
                .allowsTightening(true)
                .accessibilityIdentifier("hero-amount")
            Text(verbatim: content.heroSub)
                .font(AppFont.caption)
                .foregroundColor(.white.opacity(0.8))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topTrailing) {
            ZStack(alignment: .topTrailing) {
                Circle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 170, height: 170)
                    .offset(x: 60, y: -70)
                Circle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 100, height: 100)
                    .offset(x: 30, y: -40)
            }
            .accessibilityHidden(true)
        }
        .background(brand.primary)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
