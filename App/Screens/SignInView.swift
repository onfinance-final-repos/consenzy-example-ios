// Sign-in: the organisation's logo, name and tagline, then one row per demo customer, and "Open an account" in session
// server mode. In a real app this is your normal login; afterwards your backend, not the app, decides which customer
// the Consenzy session is minted for.
// The backend mode and session server URL live in Developer settings (the gear in the footer).

import OnFinanceConsenzy
import SwiftUI

struct SignInView: View {
    @EnvironmentObject private var state: AppState
    @State private var customers: [DemoCustomer] = []
    @State private var isLoading = false
    @State private var loadError: String?
    @State private var signingIn: DemoCustomer?
    @State private var signInError: String?
    @State private var minorChoice: DemoCustomer?
    @State private var showDeveloperSettings = false
    @State private var showSignUp = false

    var body: some View {
        let brand = state.brand
        ScrollView {
            VStack(spacing: 24) {
                header(brand)
                customersCard(brand)
                openAccount(brand)
                if let signingIn {
                    signingInBar(brand, signingIn)
                }
                if let signInError {
                    ErrorMessage(text: signInError)
                }
                footer(brand)
            }
            .padding(.horizontal, Metrics.sidePadding)
            .padding(.top, 48)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .task(id: state.connectionKey) { await reload() }
        .confirmationDialog(
            minorChoice.map { Names.firstName(fromLabel: $0.label) } ?? "",
            isPresented: Binding(get: { minorChoice != nil }, set: { if !$0 { minorChoice = nil } }),
            titleVisibility: .hidden,
            presenting: minorChoice
        ) { customer in
            Button("Continue as \(Names.firstName(fromLabel: customer.label)) (child)") {
                Task { await signIn(customer, actingAs: .dataPrincipal) }
            }
            .accessibilityIdentifier("minor-continue-as-child")
            Button("Continue as parent or guardian") {
                Task { await signIn(customer, actingAs: .guardian) }
            }
            .accessibilityIdentifier("minor-continue-as-guardian")
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: $showDeveloperSettings) {
            DeveloperSettingsSheet()
                .environmentObject(state)
        }
        .sheet(isPresented: $showSignUp) {
            SignUpView { customer in
                // The server lists the new customer too; show them now in case signing in fails.
                if !customers.contains(customer) { customers.append(customer) }
                showSignUp = false
                Task { await signIn(customer, actingAs: .dataPrincipal) } // exactly like a "Log in as" tap
            }
            .environmentObject(state)
        }
    }

    // MARK: Parts

    private func header(_ brand: Brand) -> some View {
        VStack(spacing: 12) {
            Text(verbatim: state.organization.logoInitials)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 56, height: 56)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(brand.primary))
                .accessibilityHidden(true)
            Text(verbatim: state.organization.name)
                .font(AppFont.title)
                .foregroundColor(Palette.text)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("org-name")
            Text(verbatim: brand.tagline)
                .font(AppFont.body)
                .foregroundColor(Palette.secondaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private func customersCard(_ brand: Brand) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Log in as")
                .font(AppFont.label)
                .foregroundColor(Palette.secondaryText)
                .padding(.horizontal, Metrics.cardPadding)
                .padding(.top, Metrics.cardPadding)
                .padding(.bottom, 4)

            if customers.isEmpty {
                Group {
                    if isLoading {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .accessibilityLabel("Loading customers")
                    } else if let loadError {
                        VStack(alignment: .leading, spacing: 4) {
                            ErrorMessage(text: loadError)
                            Button("Try again") { Task { await reload() } }
                                .buttonStyle(TextButtonStyle(brand: brand))
                        }
                    } else {
                        Text("No demo customers on this server.")
                            .font(AppFont.body)
                            .foregroundColor(Palette.secondaryText)
                    }
                }
                .padding(Metrics.cardPadding)
            }

            ForEach(Array(customers.enumerated()), id: \.element.id) { index, customer in
                if index > 0 { Hairline(leadingInset: 68) }
                customerRow(customer, brand)
            }
        }
        .padding(.bottom, 4)
        .card(padding: 0)
    }

    private func customerRow(_ customer: DemoCustomer, _ brand: Brand) -> some View {
        Button {
            if customer.actsThroughGuardian {
                minorChoice = customer
            } else {
                Task { await signIn(customer, actingAs: .dataPrincipal) }
            }
        } label: {
            HStack(spacing: 12) {
                Avatar(initials: Names.avatarInitials(fromLabel: customer.label), size: 40, brand: brand)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: customer.label)
                        .font(AppFont.headline)
                        .foregroundColor(Palette.text)
                        .multilineTextAlignment(.leading)
                    Text(verbatim: customer.externalRef)
                        .font(AppFont.caption)
                        .foregroundColor(Palette.secondaryText)
                    if customer.actsThroughGuardian {
                        Pill(text: "Minor · guardian consent", tone: .warning)
                            .padding(.top, 4)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Palette.secondaryText)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Metrics.cardPadding)
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(signingIn != nil)
        .accessibilityIdentifier("customer-\(customer.externalRef)")
    }

    /// "Open an account" needs the session server (`POST /signup`); the in-app demo explains where to switch.
    @ViewBuilder private func openAccount(_ brand: Brand) -> some View {
        if state.mode == .sessionServer {
            Button("Open an account") { showSignUp = true }
                .buttonStyle(PrimaryButtonStyle(brand: brand))
                .disabled(signingIn != nil)
                .accessibilityIdentifier("open-account")
        } else {
            Text("Opening an account needs a session server (Developer settings).")
                .font(AppFont.caption)
                .foregroundColor(Palette.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("open-account-unavailable")
        }
    }

    private func signingInBar(_ brand: Brand, _ customer: DemoCustomer) -> some View {
        HStack(spacing: 10) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(.white)
            Text("Signing in as \(Names.firstName(fromLabel: customer.label))…")
                .font(AppFont.bodyStrong)
                .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity, minHeight: 50)
        .background(RoundedRectangle(cornerRadius: Metrics.buttonRadius, style: .continuous).fill(brand.primary))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("signing-in")
    }

    private func footer(_ brand: Brand) -> some View {
        VStack(spacing: 4) {
            Text("Secured by Consenzy · DPDP Act, 2023")
                .font(AppFont.caption)
                .foregroundColor(Palette.secondaryText)
            Button {
                showDeveloperSettings = true
            } label: {
                Label("Developer settings", systemImage: "gearshape")
                    .font(AppFont.caption)
            }
            .buttonStyle(TextButtonStyle(brand: brand, color: Palette.secondaryText))
            .accessibilityLabel("Developer settings")
            .accessibilityIdentifier("developer-settings")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    // MARK: Actions

    /// Reloads branding (`GET /organization`) and the customer list (`GET /demo-customers`) for the selected backend.
    private func reload() async {
        isLoading = true
        loadError = nil
        signInError = nil
        await state.loadOrganization()
        do {
            customers = try await state.makeClient().demoCustomers()
        } catch {
            customers = []
            loadError = "Could not load customers. \(ErrorText.describe(error))"
        }
        isLoading = false
    }

    private func signIn(_ customer: DemoCustomer, actingAs: ActingAs) async {
        signingIn = customer
        signInError = nil
        defer { signingIn = nil }
        do {
            try await state.signIn(customer: customer, actingAs: actingAs)
        } catch {
            signInError = ErrorText.describe(error)
        }
    }
}

/// The backend switch: in-app demo (no network) or a session server URL. Connect reloads customers and branding.
struct DeveloperSettingsSheet: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var mode: BackendMode = .inAppDemo
    @State private var url = ""
    @State private var didLoad = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Backend", selection: $mode) {
                        ForEach(BackendMode.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("backend-mode")
                    if mode == .sessionServer {
                        TextField("Session server URL", text: $url)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("session-server-url")
                    }
                } header: {
                    Text("Mode")
                } footer: {
                    Text(mode == .inAppDemo
                         ? "Everything runs in the app with synthetic data. The real SDK code runs against a fake HTTP transport."
                         : "Run consenzy-example-session-server (npm start). From the simulator it is http://localhost:8787; an organisation's URL keeps its /o/<slug> path.")
                }

                Section {
                    Button("Connect") { connect() }
                        .accessibilityIdentifier("connect")
                } footer: {
                    Text("Connected to \(state.organization.name) (\(state.mode.title)).")
                }
            }
            .navigationTitle("Developer settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                guard !didLoad else { return }
                mode = state.mode
                url = state.sessionServerURL
                didLoad = true
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func connect() {
        state.mode = mode
        state.sessionServerURL = url.trimmingCharacters(in: .whitespacesAndNewlines)
        state.connectionAttempt += 1
        dismiss()
    }
}
