// One rights form (DPDP ss.11-14), filed with the SDK's typed `DataRequestSubmission` through
// `ConsentSession.fileDataRequest(_:)`. The SDK checks the details on the device before sending; the server stays
// authoritative. The field rules and the submission live in `RightsFormInput` (App/Model/PrivacyContent.swift).

import OnFinanceConsenzy
import SwiftUI

struct RightsRequestSheet: View {
    let kind: RightsKind
    let session: SignedInSession
    let onFiled: () -> Void

    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var input = RightsFormInput()
    @State private var isSending = false
    @State private var errorMessage: String?

    var body: some View {
        let brand = state.brand
        NavigationStack {
            Form {
                Section {
                    fields
                } footer: {
                    Text(verbatim: explainer)
                }

                if kind == .erasure {
                    Section {
                        Label {
                            Text("Some data must be kept by law, e.g. KYC records.")
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                        }
                        .font(AppFont.body)
                        .foregroundColor(Palette.warning)
                        .listRowBackground(Palette.warningBackground)
                    }
                }

                if let errorMessage {
                    Section {
                        ErrorMessage(text: errorMessage)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    Task { await send() }
                } label: {
                    if isSending {
                        ProgressView().progressViewStyle(.circular).tint(.white)
                    } else {
                        Text("Send request")
                    }
                }
                .buttonStyle(PrimaryButtonStyle(brand: brand))
                .disabled(!input.isComplete(for: kind) || isSending)
                .padding(.horizontal, Metrics.sidePadding)
                .padding(.vertical, 12)
                .background(Palette.background.ignoresSafeArea(edges: .bottom))
                .accessibilityIdentifier("send-request")
            }
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .tint(brand.primary)
    }

    @ViewBuilder private var fields: some View {
        switch kind {
        case .access:
            TextField("Note (optional)", text: $input.note, axis: .vertical)
                .lineLimit(2...5)
                .accessibilityIdentifier("field-note")
        case .correction:
            TextField("Field, e.g. Address line 1", text: $input.fieldName)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier("field-name")
            TextField("New value", text: $input.newValue)
                .accessibilityIdentifier("field-value")
        case .erasure:
            TextField("Reason (optional)", text: $input.reason, axis: .vertical)
                .lineLimit(2...5)
                .accessibilityIdentifier("field-reason")
        case .grievance:
            TextField("What went wrong?", text: $input.grievance, axis: .vertical)
                .lineLimit(3...8)
                .accessibilityIdentifier("field-grievance")
        case .nomination:
            TextField("Nominee name", text: $input.nomineeName)
                .textInputAutocapitalization(.words)
                .accessibilityIdentifier("field-nominee-name")
            TextField("Relationship, e.g. Parent", text: $input.relationship)
                .accessibilityIdentifier("field-relationship")
            TextField("Nominee email (optional)", text: $input.nomineeEmail)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier("field-nominee-email")
            TextField("Nominee phone (optional)", text: $input.nomineePhone)
                .keyboardType(.phonePad)
                .accessibilityIdentifier("field-nominee-phone")
        }
    }

    private var explainer: String {
        switch kind {
        case .access: return "We will send you a summary of the personal data we hold about you and how we use it."
        case .correction: return "Tell us which detail is wrong and what it should be."
        case .erasure: return "We will erase the personal data we no longer need to keep."
        case .grievance: return "Our Grievance Officer will look into it."
        case .nomination: return "Someone who can exercise your rights if you cannot. Add an email or a phone number so we can reach them."
        }
    }

    /// `POST /v1/me/data-requests` with an Idempotency-Key the SDK reuses across its retries.
    private func send() async {
        isSending = true
        defer { isSending = false }
        errorMessage = nil
        do {
            _ = try await session.consent.fileDataRequest(input.submission(for: kind))
            onFiled()
            dismiss()
        } catch {
            errorMessage = ErrorText.describe(error, firstName: state.firstName)
        }
    }
}
