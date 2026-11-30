// "Open an account": the sign-up form's on-device checks, which use the same rules and the same messages as the
// session server's `parseSignup`, and the `POST /signup` body. The server stays authoritative.

import Foundation
import OnFinanceConsenzy

/// `POST /signup` body. `email` is left out when empty; `phone` is the digits as typed (the server adds +91).
struct SignupRequest: Encodable, Equatable, Sendable {
    let fullName: String
    let phone: String
    let email: String?
    let preferredLanguage: String

    enum CodingKeys: String, CodingKey {
        case phone, email
        case fullName = "full_name"
        case preferredLanguage = "preferred_language"
    }
}

/// What the customer typed into the sign-up form.
struct SignupForm: Equatable, Sendable {
    enum Field: CaseIterable, Sendable {
        case name, phone, email
    }

    static let nameRequired = "Enter your full name."
    static let nameTooLong = "Your name must be 200 characters or fewer."
    static let phoneInvalid = "Enter a 10-digit Indian mobile number."
    static let emailInvalid = "Enter a valid email address, or leave it empty."
    static let nameMax = 200

    var fullName = ""
    var phone = ""
    var email = ""
    var language: Language = .english

    /// The name trimmed, with runs of spaces collapsed (as the server stores it).
    var normalizedName: String {
        fullName.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// The phone without spaces or dashes.
    var compactPhone: String {
        phone.filter { !$0.isWhitespace && $0 != "-" }
    }

    var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Every problem, by field. Empty when the form can be sent.
    func problems() -> [Field: String] {
        var problems: [Field: String] = [:]
        let name = normalizedName
        if name.isEmpty {
            problems[.name] = Self.nameRequired
        } else if name.utf16.count > Self.nameMax { // JavaScript string length, as the server counts it
            problems[.name] = Self.nameTooLong
        }
        if Self.nationalNumber(compactPhone) == nil {
            problems[.phone] = Self.phoneInvalid
        }
        if !trimmedEmail.isEmpty, !Self.isEmail(trimmedEmail) {
            problems[.email] = Self.emailInvalid
        }
        return problems
    }

    /// The first problem in the server's order (name, phone, email), or nil.
    var firstProblem: String? {
        let found = problems()
        return Field.allCases.lazy.compactMap { found[$0] }.first
    }

    /// The request to send, or nil while the form has a problem.
    func request() -> SignupRequest? {
        guard problems().isEmpty else { return nil }
        return SignupRequest(
            fullName: normalizedName,
            phone: compactPhone,
            email: trimmedEmail.isEmpty ? nil : trimmedEmail,
            preferredLanguage: language == .hindi ? "hi" : "en"
        )
    }

    /// The server's rule `^(?:\+91|0)?([6-9]\d{9})$` on the compact phone: the 10-digit number, or nil.
    static func nationalNumber(_ compact: String) -> String? {
        var digits = Substring(compact)
        if digits.hasPrefix("+91") {
            digits = digits.dropFirst(3)
        } else if digits.hasPrefix("0") {
            digits = digits.dropFirst()
        }
        guard digits.count == 10,
              digits.allSatisfy({ $0.isASCII && $0.isNumber }),
              let first = digits.first, "6789".contains(first)
        else { return nil }
        return String(digits)
    }

    /// The server's rule `^[^\s@]+@[^\s@]+\.[^\s@]+$`.
    static func isEmail(_ s: String) -> Bool {
        guard !s.contains(where: { $0.isWhitespace }) else { return false }
        let parts = s.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty else { return false }
        let domain = parts[1]
        guard domain.count >= 3 else { return false }
        return domain.dropFirst().dropLast().contains(".")
    }
}
