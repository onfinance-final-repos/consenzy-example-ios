// Privacy-centre logic without SwiftUI: the five rights forms and the typed SDK submission each one files, how a
// rights request is shown, the marketing consent used by Home and Offers, and date formatting.

import Foundation
import OnFinanceConsenzy

/// The rights rows in Privacy, in order. Each opens a form and files through `ConsentSession.fileDataRequest(_:)`.
enum RightsKind: String, CaseIterable, Identifiable, Sendable {
    case access, correction, erasure, grievance, nomination

    var id: String { rawValue }

    var title: String {
        switch self {
        case .access: return "Get a copy of my data"
        case .correction: return "Correct my details"
        case .erasure: return "Erase my data"
        case .grievance: return "Raise a grievance"
        case .nomination: return "Nominate someone"
        }
    }

    var symbol: String {
        switch self {
        case .access: return "doc.on.doc"
        case .correction: return "pencil"
        case .erasure: return "trash"
        case .grievance: return "exclamationmark.bubble"
        case .nomination: return "person.badge.plus"
        }
    }

    /// Stable accessibility identifier for UI tests.
    var testID: String { "rights-\(rawValue)" }
}

/// What the customer typed into a rights form.
struct RightsFormInput: Equatable, Sendable {
    var note = ""
    var fieldName = ""
    var newValue = ""
    var reason = ""
    var grievance = ""
    var nomineeName = ""
    var relationship = ""
    var nomineeEmail = ""
    var nomineePhone = ""

    /// Whether the required fields for `kind` are filled in (the send button is disabled otherwise).
    func isComplete(for kind: RightsKind) -> Bool {
        switch kind {
        case .access, .erasure:
            return true
        case .correction:
            return !Self.fieldKey(fieldName).isEmpty && !Self.trimmed(newValue).isEmpty
        case .grievance:
            return !Self.trimmed(grievance).isEmpty
        case .nomination:
            // The SDK and the server also need a way to reach the nominee: an email or a phone number.
            return !Self.trimmed(nomineeName).isEmpty && !Self.trimmed(relationship).isEmpty
                && (!Self.trimmed(nomineeEmail).isEmpty || !Self.trimmed(nomineePhone).isEmpty)
        }
    }

    /// The typed submission the SDK validates on the device and sends as `POST /v1/me/data-requests`.
    func submission(for kind: RightsKind) -> DataRequestSubmission {
        switch kind {
        case .access:
            return .access(AccessDetails(note: Self.optional(note)))
        case .correction:
            return .correction(CorrectionDetails(fields: [Self.fieldKey(fieldName): .string(Self.trimmed(newValue))]))
        case .erasure:
            return .erasure(ErasureDetails(reason: Self.optional(reason)))
        case .grievance:
            return .grievance(GrievanceDetails(description: Self.trimmed(grievance)))
        case .nomination:
            return .nomination(NominationDetails(
                nomineeName: Self.trimmed(nomineeName),
                nomineeEmail: Self.optional(nomineeEmail),
                nomineePhone: Self.optional(nomineePhone).map(Self.e164),
                relationship: Self.trimmed(relationship)
            ))
        }
    }

    /// The API wants field names like `address_line1`: "Address line 1" → "address_line_1".
    static func fieldKey(_ raw: String) -> String {
        var key = ""
        for scalar in raw.lowercased().unicodeScalars {
            let isAllowed = ("a"..."z").contains(scalar) || ("0"..."9").contains(scalar)
            if isAllowed {
                key.unicodeScalars.append(scalar)
            } else if !key.isEmpty, !key.hasSuffix("_") {
                key += "_"
            }
        }
        while key.hasSuffix("_") { key.removeLast() }
        if let first = key.unicodeScalars.first, ("0"..."9").contains(first) { key = "field_" + key }
        return String(key.prefix(64))
    }

    /// Indian mobile numbers to E.164: "98123 45678" → "+919812345678". Anything else is passed on as typed (minus
    /// spaces) for the SDK to validate.
    static func e164(_ raw: String) -> String {
        let compact = raw.filter { !" -()".contains($0) }
        let digits = compact.filter(\.isNumber)
        if compact.hasPrefix("+") { return compact }
        if digits.count == compact.count {
            if digits.count == 10 { return "+91" + digits }
            if digits.count == 12, digits.hasPrefix("91") { return "+" + digits }
            if digits.count == 11, digits.hasPrefix("0") { return "+91" + digits.dropFirst() }
        }
        return compact
    }

    private static func trimmed(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
    private static func optional(_ s: String) -> String? {
        let t = trimmed(s)
        return t.isEmpty ? nil : t
    }
}

enum PillTone: Equatable, Sendable {
    case neutral, warning, success, danger
}

/// How a rights request appears under "My requests".
enum RequestDisplay {
    static func typeTitle(_ type: DataRequestType) -> String {
        switch type {
        case .access: return "Data access"
        case .correction: return "Correction"
        case .completion: return "Completion"
        case .updating: return "Update"
        case .erasure: return "Erasure"
        case .grievance: return "Grievance"
        case .nomination: return "Nomination"
        default: return type.rawValue.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    static func channelText(_ channel: DataRequestChannel?) -> String {
        guard let channel else { return "via unknown channel" }
        switch channel {
        case .whatsapp: return "via WhatsApp"
        case .sms: return "via SMS"
        default: return "via \(channel.rawValue.replacingOccurrences(of: "_", with: " "))"
        }
    }

    static func statusLabel(_ status: DataRequestStatus) -> String {
        switch status {
        case .received: return "Received"
        case .inProgress: return "In progress"
        case .awaitingPrincipal: return "Awaiting you"
        case .completed: return "Completed"
        case .rejected: return "Rejected"
        case .withdrawn: return "Withdrawn"
        default: return status.rawValue.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    /// Received = neutral, In progress = warning, Completed = success, Rejected/Withdrawn = danger.
    static func statusTone(_ status: DataRequestStatus) -> PillTone {
        switch status {
        case .inProgress, .awaitingPrincipal: return .warning
        case .completed: return .success
        case .rejected, .withdrawn: return .danger
        default: return .neutral
        }
    }
}

/// "device_id" → "Device id", for the data-category chips.
func humanizedCategory(_ code: String) -> String {
    let words = code.replacingOccurrences(of: "_", with: " ")
    return words.prefix(1).uppercased() + words.dropFirst()
}

/// Dates the way every demo app shows them.
enum DisplayDate {
    /// "27 Nov 2026".
    static func dayMonthYear(_ date: Date, timeZone: TimeZone = .current) -> String {
        formatter("d MMM yyyy", timeZone).string(from: date)
    }

    /// "27 Nov 2026, 16:05".
    static func dayMonthYearTime(_ date: Date, timeZone: TimeZone = .current) -> String {
        formatter("d MMM yyyy, HH:mm", timeZone).string(from: date)
    }

    private static func formatter(_ format: String, _ timeZone: TimeZone) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = timeZone
        f.dateFormat = format
        return f
    }
}

/// The `marketing` purpose: Home's offers nudge and the Offers tab both check it with the backend and can turn it on.
enum MarketingConsent {
    static let purposeCode = "marketing"

    struct NotInNotice: Error, LocalizedError {
        var errorDescription: String? { "This organisation's notice has no marketing purpose." }
    }

    /// The backend's consent check (`POST /consent-check`). Callers fail closed: an error means "not allowed".
    static func check(_ session: SignedInSession) async throws -> ConsentCheckResult {
        try await session.client.checkConsent(externalRef: session.externalRef, purposeCode: purposeCode)
    }

    /// Records consent for the marketing purpose only, from the current notice (`giveConsent` with that one id).
    static func turnOn(_ session: SignedInSession) async throws {
        let notice = try await session.consent.currentNotice()
        guard let purpose = notice.purposes.first(where: { $0.code == purposeCode }) else { throw NotInNotice() }
        _ = try await session.consent.giveConsent(noticeId: notice.id, purposeIds: [purpose.id])
    }
}

/// Build-time configuration.
enum AppConfig {
    /// Info.plist key (set from the `CONSENZY_SESSION_SERVER_URL` build setting) and launch argument
    /// (`-ConsenzySessionServerURL https://…`) holding a default session server URL.
    static let sessionServerURLKey = "ConsenzySessionServerURL"
    /// Pre-filled in Developer settings when nothing was configured (the simulator shares the Mac's localhost).
    static let localSessionServerURL = "http://localhost:8787"

    /// The configured default session server URL, if any. A launch argument wins over Info.plist.
    static func configuredSessionServerURL(bundle: Bundle = .main, defaults: UserDefaults = .standard) -> String? {
        resolve(
            launchArgument: defaults.string(forKey: sessionServerURLKey),
            infoPlist: bundle.object(forInfoDictionaryKey: sessionServerURLKey) as? String
        )
    }

    /// The first non-empty value; an unexpanded `$(…)` build-setting reference counts as empty.
    static func resolve(launchArgument: String?, infoPlist: String?) -> String? {
        for candidate in [launchArgument, infoPlist] {
            guard let value = candidate?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !value.isEmpty, !value.hasPrefix("$(") else { continue }
            return value
        }
        return nil
    }
}
