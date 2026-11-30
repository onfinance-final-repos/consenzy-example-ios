import Foundation
import OnFinanceConsenzy
import SwiftUI

/// User-facing text for errors from the SDK and from the session server.
enum ErrorText {
    /// - Parameter firstName: the signed-in customer's first name, for the guardian-required message.
    static func describe(_ error: Error, firstName: String? = nil) -> String {
        switch error {
        case let error as ConsentAPIError:
            if error.isGuardianRequired { return guardianRequired(firstName: firstName) }
            if let capability = error.missingCapability { return "This session lacks the \(capability.rawValue) capability." }
            return "Consenzy answered \(error.status): \(error.message)"
        case let error as ConsentClientError:
            return error.description
        case let error as SessionServerError:
            return error.errorDescription ?? "Session server error"
        default:
            return error.localizedDescription
        }
    }

    /// DPDP s.9: only a parent or lawful guardian can consent for a child.
    static func guardianRequired(firstName: String?) -> String {
        let name = (firstName?.isEmpty == false) ? firstName! : "this customer"
        return "A parent or guardian must give consent for \(name) (DPDP Act s.9)."
    }
}

/// A label/value row for session details.
struct FieldRow: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: label).font(AppFont.caption).foregroundColor(Palette.secondaryText)
            Text(verbatim: value).font(.system(size: 14).monospaced()).foregroundColor(Palette.text).textSelection(.enabled)
        }
        .padding(.vertical, 2)
    }
}
