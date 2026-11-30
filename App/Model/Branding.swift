// Which organisation the app is connected to, and how it looks. The session server answers `GET /organization` with
// `{"slug", "name", "re_type"}`; `re_type` picks the colours, the tagline and the fake banking content. Pure data, no
// SwiftUI, so the tests can check every value.

import Foundation

/// The kind of regulated entity (`re_type`). Null or a value this app does not know reads as `.bank`.
enum REType: String, CaseIterable, Sendable {
    case bank = "Bank"
    case nbfc = "NBFC"
    case insurer = "Insurer"
    case amc = "AMC"
    case payments = "Payments"

    init(serverValue: String?) {
        let value = serverValue?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self = Self.allCases.first { $0.rawValue.lowercased() == value } ?? .bank
    }
}

/// `GET /organization`: who the app is talking to, for its branding. Never a key.
struct Organization: Decodable, Equatable, Sendable {
    let slug: String
    let name: String
    let reType: REType

    /// In-app demo mode, and whenever `GET /organization` fails.
    static let fallback = Organization(slug: "demo", name: "Demo Bank", reType: .bank)

    init(slug: String, name: String, reType: REType) {
        self.slug = slug
        self.name = name
        self.reType = reType
    }

    enum CodingKeys: String, CodingKey {
        case slug, name
        case reType = "re_type"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        slug = try c.decodeIfPresent(String.self, forKey: .slug) ?? ""
        let decodedName = try c.decodeIfPresent(String.self, forKey: .name)?.trimmingCharacters(in: .whitespacesAndNewlines)
        name = (decodedName?.isEmpty == false ? decodedName : nil) ?? Organization.fallback.name
        reType = REType(serverValue: try c.decodeIfPresent(String.self, forKey: .reType))
    }

    var brand: Brand { Brand.of(reType) }
    /// The square logo's letters ("Demo Bank" → "DB").
    var logoInitials: String { Names.logoInitials(orgName: name) }
}

/// Colours (as 0xRRGGBB) and the sign-in tagline for one `re_type`.
struct Brand: Equatable, Sendable {
    let primaryHex: UInt32
    let primaryDarkHex: UInt32
    let tintHex: UInt32
    let tagline: String

    static func of(_ type: REType) -> Brand {
        switch type {
        case .bank: return Brand(primaryHex: 0x1D4ED8, primaryDarkHex: 0x1E3A8A, tintHex: 0xEFF4FF, tagline: "Banking that respects your data")
        case .nbfc: return Brand(primaryHex: 0x0F766E, primaryDarkHex: 0x134E4A, tintHex: 0xE8FAF6, tagline: "Loans in minutes, on your terms")
        case .insurer: return Brand(primaryHex: 0x15803D, primaryDarkHex: 0x14532D, tintHex: 0xECFBF1, tagline: "Cover for every stage of life")
        case .amc: return Brand(primaryHex: 0x6D28D9, primaryDarkHex: 0x4C1D95, tintHex: 0xF4EFFF, tagline: "Invest with clarity")
        case .payments: return Brand(primaryHex: 0xC2410C, primaryDarkHex: 0x7C2D12, tintHex: 0xFFF3EC, tagline: "Pay anyone, instantly")
        }
    }
}

/// Names and initials derived from the demo customer's label and the organisation's name.
enum Names {
    /// The first word of the label, letters only: "Asha (adult customer)" → "Asha", "Kabir, 12 (minor…)" → "Kabir".
    static func firstName(fromLabel label: String) -> String {
        let firstWord = label.split(whereSeparator: { $0.isWhitespace }).first.map(String.init) ?? ""
        let letters = String(firstWord.prefix { $0.isLetter })
        return letters.isEmpty ? firstWord : letters
    }

    /// The avatar letter: the initial of the label's first word ("Asha (adult customer)" → "A").
    static func avatarInitials(fromLabel label: String) -> String {
        firstName(fromLabel: label).first.map { String($0).uppercased() } ?? "?"
    }

    /// The profile name: the label up to the first "(" ("Asha (adult customer)" → "Asha").
    static func displayName(fromLabel label: String) -> String {
        let head = label.split(separator: "(", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? label
        let trimmed = head.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? label : trimmed
    }

    /// Drop a leading "OnFi ", then the first letters of the first two words: "OnFi Demo Life Insurance" → "DL".
    static func logoInitials(orgName: String) -> String {
        var name = orgName.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.lowercased().hasPrefix("onfi ") { name = String(name.dropFirst(5)) }
        let letters = name.split(whereSeparator: { $0.isWhitespace }).prefix(2).compactMap(\.first)
        let initials = letters.map { String($0).uppercased() }.joined()
        return initials.isEmpty ? "?" : initials
    }

    /// "Good morning" before 12:00, "Good afternoon" 12:00 to 17:00, "Good evening" from 17:00.
    static func greeting(hour: Int) -> String {
        if hour < 12 { return "Good morning" }
        if hour < 17 { return "Good afternoon" }
        return "Good evening"
    }

    /// The Payments wallet's UPI ID: "asha@onfipay".
    static func upiId(firstName: String) -> String {
        "\(firstName.lowercased())@onfipay"
    }
}
