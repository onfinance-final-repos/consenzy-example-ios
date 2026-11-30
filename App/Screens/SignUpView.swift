// "Open an account" (session server mode only). Checks the details on the device with the server's rules and
// messages, sends `POST /signup`, and hands the new customer back to the sign-in screen, which signs them in exactly
// like a "Log in as" tap. They have no consents yet, so the privacy-choices screen comes next.

import OnFinanceConsenzy
import SwiftUI

struct SignUpView: View {
    /// Called with the customer the server created (201).
    let onCreated: (DemoCustomer) -> Void

    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var form = SignupForm()
    /// Field messages appear after the first "Create account" tap, then update as the customer types.
    @State private var showProblems = false
    @State private var isSending = false
    @State private var serverError: String?

    var body: some View {
        let brand = state.brand
        let problems = showProblems ? form.problems() : [:]
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header(brand)
                    VStack(alignment: .leading, spacing: 16) {
                        field("Full name", problem: problems[.name]) {
                            TextField("Full name", text: $form.fullName)
                                .textContentType(.name)
                                .textInputAutocapitalization(.words)
                                .autocorrectionDisabled()
                                .accessibilityIdentifier("signup-name")
                        }
                        field("Mobile number", problem: problems[.phone]) {
                            HStack(spacing: 10) {
                                Text("+91")
                                    .font(AppFont.bodyStrong)
                                    .foregroundColor(Palette.text)
                                    .accessibilityLabel("Country code plus 91")
                                Rectangle().fill(Palette.hairline).frame(width: 1, height: 22)
                                TextField("10-digit number", text: $form.phone)
                                    .keyboardType(.phonePad)
                                    .textContentType(.telephoneNumber)
                                    .accessibilityIdentifier("signup-phone")
                            }
                        }
                        field("Email (optional)", problem: problems[.email]) {
                            TextField("name@example.com", text: $form.email)
                                .keyboardType(.emailAddress)
                                .textContentType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .accessibilityIdentifier("signup-email")
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Preferred language")
                                .font(AppFont.label)
                                .foregroundColor(Palette.text)
                            LanguageSegments(selection: $form.language, brand: brand)
                        }
                    }
                    .card()

                    if let serverError {
                        ErrorMessage(text: serverError)
                    }

                    Button {
                        Task { await submit() }
                    } label: {
                        if isSending {
                            ProgressView().progressViewStyle(.circular).tint(.white)
                        } else {
                            Text("Create account")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle(brand: brand))
                    .disabled(isSending)
                    .accessibilityIdentifier("signup-submit")

                    Text(verbatim: "Your details are stored by \(state.organization.name) in Consenzy (demo).")
                        .font(AppFont.caption)
                        .foregroundColor(Palette.secondaryText)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, Metrics.sidePadding)
                .padding(.vertical, 16)
            }
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(isSending)
                }
            }
        }
        .tint(brand.primary)
        .presentationDetents([.large])
        .interactiveDismissDisabled(isSending)
    }

    // MARK: Parts

    private func header(_ brand: Brand) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: state.organization.logoInitials)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 56, height: 56)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(brand.primary))
                .accessibilityHidden(true)
            Text(verbatim: "Open your \(state.organization.name) account")
                .font(AppFont.title)
                .foregroundColor(Palette.text)
                .accessibilityAddTraits(.isHeader)
            Text("Takes a minute. We ask for your privacy choices next, and share nothing until you agree.")
                .font(AppFont.body)
                .foregroundColor(Palette.secondaryText)
        }
    }

    /// A labelled input with a hairline box and, after a submit attempt, its problem in red.
    private func field<Input: View>(_ label: String, problem: String?, @ViewBuilder input: () -> Input) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: label)
                .font(AppFont.label)
                .foregroundColor(Palette.text)
            input()
                .font(AppFont.body)
                .foregroundColor(Palette.text)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: Metrics.buttonRadius, style: .continuous)
                        .stroke(problem == nil ? Palette.hairline : Palette.danger, lineWidth: 1)
                )
            if let problem {
                Text(verbatim: problem)
                    .font(AppFont.caption)
                    .foregroundColor(Palette.danger)
            }
        }
    }

    // MARK: Actions

    private func submit() async {
        serverError = nil
        showProblems = true
        guard let request = form.request() else { return } // the field messages say what to fix
        isSending = true
        defer { isSending = false }
        do {
            let customer = try await state.makeClient().signUp(request)
            onCreated(customer)
        } catch let error as SessionServerError {
            serverError = error.detail // 422 / 429 / 502: the server's plain message
        } catch {
            serverError = ErrorText.describe(error)
        }
    }
}

/// English | हिन्दी as two segments, each with its own test id.
private struct LanguageSegments: View {
    @Binding var selection: Language
    let brand: Brand

    var body: some View {
        HStack(spacing: 4) {
            segment(.english, id: "signup-lang-en")
            segment(.hindi, id: "signup-lang-hi")
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Palette.neutralBackground))
    }

    private func segment(_ language: Language, id: String) -> some View {
        let isSelected = selection == language
        return Button {
            selection = language
        } label: {
            Text(verbatim: language.endonym)
                .font(AppFont.label)
                .foregroundColor(isSelected ? brand.primary : Palette.secondaryText)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isSelected ? Palette.surface : Color.clear)
                        .shadow(color: Color.black.opacity(isSelected ? 0.08 : 0), radius: 2, y: 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}
