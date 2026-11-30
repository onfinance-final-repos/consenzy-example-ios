// The design's pure logic and content tables (DESIGN.md sections 1, 3 and 4): rupee formatting, names and initials,
// branding per re_type, the fake banking content, `/organization` decoding, build configuration, and the rights forms.
// Every demo app shows exactly these values, so the tests pin them.

import Foundation
import OnFinanceConsenzy
import XCTest
@testable import ConsenzyExample

final class ContentTests: XCTestCase {
    private let minus = "\u{2212}"

    // MARK: INR

    func testIndianGrouping() {
        XCTAssertEqual(INR.group("0"), "0")
        XCTAssertEqual(INR.group("999"), "999")
        XCTAssertEqual(INR.group("1000"), "1,000")
        XCTAssertEqual(INR.group("124560"), "1,24,560")
        XCTAssertEqual(INR.group("10000000"), "1,00,00,000")
        XCTAssertEqual(INR.group("123456789"), "12,34,56,789")
    }

    func testRupeeFormatting() {
        XCTAssertEqual(INR.format(paise: 12_456_050), "₹1,24,560.50")
        XCTAssertEqual(INR.format(paise: 1_000_000_000, showPaise: false), "₹1,00,00,000")
        XCTAssertEqual(INR.format(paise: 3_000), "₹30.00")
        XCTAssertEqual(INR.format(paise: 5), "₹0.05")
        XCTAssertEqual(INR.format(paise: -48_600), "₹486.00") // the sign is the caller's
        XCTAssertEqual(INR.signed(paise: 8_500_000), "+₹85,000.00")
        XCTAssertEqual(INR.signed(paise: -48_600), "\(minus)₹486.00")
        XCTAssertEqual(INR.signed(paise: 31_240), "+₹312.40")
    }

    // MARK: Names, initials, greeting

    func testNamesFromDemoCustomerLabels() {
        XCTAssertEqual(Names.firstName(fromLabel: "Asha (adult customer)"), "Asha")
        XCTAssertEqual(Names.firstName(fromLabel: "Kabir, 12 (minor: consent by a verified guardian)"), "Kabir")
        XCTAssertEqual(Names.firstName(fromLabel: "Asha (adult customer) · OnFi Demo Bank"), "Asha")
        XCTAssertEqual(Names.avatarInitials(fromLabel: "Asha (adult customer)"), "A")
        XCTAssertEqual(Names.avatarInitials(fromLabel: "kabir, 12"), "K")
        XCTAssertEqual(Names.avatarInitials(fromLabel: ""), "?")
        XCTAssertEqual(Names.displayName(fromLabel: "Asha (adult customer)"), "Asha")
        XCTAssertEqual(Names.displayName(fromLabel: "Kabir, 12 (minor: consent by a verified guardian)"), "Kabir, 12")
        XCTAssertEqual(Names.displayName(fromLabel: "CUST-0001"), "CUST-0001")
        XCTAssertEqual(Names.upiId(firstName: "Asha"), "asha@onfipay")
    }

    func testLogoInitials() {
        XCTAssertEqual(Names.logoInitials(orgName: "Demo Bank"), "DB")
        XCTAssertEqual(Names.logoInitials(orgName: "OnFi Demo Bank"), "DB")
        XCTAssertEqual(Names.logoInitials(orgName: "OnFi Demo Life Insurance"), "DL")
        XCTAssertEqual(Names.logoInitials(orgName: "OnFi Demo Pay"), "DP")
        XCTAssertEqual(Names.logoInitials(orgName: "Acme"), "A")
        XCTAssertEqual(Organization.fallback.logoInitials, "DB")
    }

    func testGreetingByHour() {
        XCTAssertEqual(Names.greeting(hour: 0), "Good morning")
        XCTAssertEqual(Names.greeting(hour: 11), "Good morning")
        XCTAssertEqual(Names.greeting(hour: 12), "Good afternoon")
        XCTAssertEqual(Names.greeting(hour: 16), "Good afternoon")
        XCTAssertEqual(Names.greeting(hour: 17), "Good evening")
        XCTAssertEqual(Names.greeting(hour: 23), "Good evening")
    }

    // MARK: Branding and /organization

    func testOrganizationDecoding() throws {
        func decode(_ json: String) throws -> Organization {
            try JSONDecoder().decode(Organization.self, from: Data(json.utf8))
        }
        let nbfc = try decode(#"{"slug":"onfi-demo-nbfc","name":"OnFi Demo Finance","re_type":"NBFC"}"#)
        XCTAssertEqual(nbfc, Organization(slug: "onfi-demo-nbfc", name: "OnFi Demo Finance", reType: .nbfc))
        XCTAssertEqual(nbfc.logoInitials, "DF")
        XCTAssertEqual(try decode(#"{"slug":"default","name":"Consenzy organisation","re_type":null}"#).reType, .bank)
        XCTAssertEqual(try decode(#"{"slug":"x","name":"X Broking","re_type":"Broker"}"#).reType, .bank)
        XCTAssertEqual(try decode(#"{"slug":"x","name":"X"}"#).reType, .bank)
        XCTAssertEqual(try decode(#"{"slug":"x","name":"X","re_type":"insurer"}"#).reType, .insurer)
        XCTAssertEqual(try decode(#"{"slug":"x","name":"  ","re_type":"AMC"}"#).name, "Demo Bank")
        XCTAssertEqual(Organization.fallback, Organization(slug: "demo", name: "Demo Bank", reType: .bank))
    }

    func testBrandPerType() {
        let expected: [REType: (UInt32, UInt32, UInt32, String)] = [
            .bank: (0x1D4ED8, 0x1E3A8A, 0xEFF4FF, "Banking that respects your data"),
            .nbfc: (0x0F766E, 0x134E4A, 0xE8FAF6, "Loans in minutes, on your terms"),
            .insurer: (0x15803D, 0x14532D, 0xECFBF1, "Cover for every stage of life"),
            .amc: (0x6D28D9, 0x4C1D95, 0xF4EFFF, "Invest with clarity"),
            .payments: (0xC2410C, 0x7C2D12, 0xFFF3EC, "Pay anyone, instantly"),
        ]
        for type in REType.allCases {
            let brand = Brand.of(type)
            let want = expected[type]!
            XCTAssertEqual(brand.primaryHex, want.0, "\(type)")
            XCTAssertEqual(brand.primaryDarkHex, want.1, "\(type)")
            XCTAssertEqual(brand.tintHex, want.2, "\(type)")
            XCTAssertEqual(brand.tagline, want.3, "\(type)")
        }
    }

    // MARK: Banking content

    func testEveryTypeHasFourActionsFiveRowsThreeOffers() {
        for type in REType.allCases {
            let content = BankingContent.of(type, firstName: "Asha")
            XCTAssertEqual(content.actions.count, 4, "\(type)")
            XCTAssertEqual(content.activity.count, 5, "\(type)")
            XCTAssertEqual(content.offers.count, 3, "\(type)")
        }
    }

    func testBankContent() {
        let bank = BankingContent.of(.bank, firstName: "Asha")
        XCTAssertEqual(bank.heroLabel, "Savings account ••4821")
        XCTAssertEqual(bank.heroAmount, "₹2,45,80,560.50")
        XCTAssertEqual(bank.heroSub, "Available balance")
        XCTAssertEqual(bank.actions.map(\.title), ["Send money", "Pay bills", "Cards", "Statements"])
        XCTAssertEqual(bank.activity.map(\.title), ["Salary credit", "Food order", "Electricity bill", "UPI to Ravi", "Interest credit"])
        XCTAssertEqual(bank.activity.map(\.when), ["25 Nov", "Today", "24 Nov", "23 Nov", "21 Nov"])
        XCTAssertEqual(bank.activity.compactMap(\.amountText),
                       ["+₹12,50,000.00", "\(minus)₹486.00", "\(minus)₹2,140.00", "\(minus)₹1,200.00", "+₹1,62,312.40"])
        XCTAssertEqual(bank.activity.map(\.symbol),
                       ["arrow.down.left", "arrow.up.right", "arrow.up.right", "arrow.up.right", "arrow.down.left"])
        XCTAssertEqual(bank.offers.map(\.title), ["Pre-approved personal loan", "Cashback credit card", "Fixed deposit at 7.4%"])
        XCTAssertEqual(bank.offers.map(\.text), [
            "Up to ₹50,00,000 at 10.5% p.a., money in your account in minutes",
            "5% back on groceries and bills, no joining fee", "444-day deposit, start with ₹1,00,000",
        ])
    }

    func testNBFCContent() {
        let nbfc = BankingContent.of(.nbfc, firstName: "Asha")
        XCTAssertEqual(nbfc.heroLabel, "Home loan ••7710")
        XCTAssertEqual(nbfc.heroAmount, "₹1,18,45,800.00")
        XCTAssertEqual(nbfc.heroSub, "Outstanding · next EMI ₹1,12,450 on 5 Dec")
        XCTAssertEqual(nbfc.actions.map(\.title), ["Pay EMI", "Loan statement", "Top-up loan", "Foreclose"])
        XCTAssertEqual(nbfc.activity.compactMap(\.amountText),
                       ["\(minus)₹1,12,450.00", "\(minus)₹1,12,450.00", "\(minus)₹10,00,000.00", "+₹1,50,00,000.00", "\(minus)₹29,500.00"])
        XCTAssertEqual(nbfc.offers.map(\.title), ["Top-up loan", "Gold loan at 0.9% a month", "Business loan"])
        XCTAssertEqual(nbfc.offers.map(\.text), [
            "Up to ₹25,00,000 more on your current loan, same EMI date",
            "Cash against gold in 30 minutes at a branch near you", "Up to ₹2,00,00,000 for your business",
        ])
    }

    func testInsurerContentHasRowsWithoutAmounts() {
        let insurer = BankingContent.of(.insurer, firstName: "Asha")
        XCTAssertEqual(insurer.heroLabel, "Term life cover")
        XCTAssertEqual(insurer.heroAmount, "₹5,00,00,000")
        XCTAssertEqual(insurer.heroSub, "Policy ••5521 · premium ₹62,400 due 12 Jan")
        XCTAssertEqual(insurer.actions.map(\.title), ["Pay premium", "File a claim", "Policy documents", "Add nominee"])
        XCTAssertEqual(insurer.activity.map(\.amountText),
                       ["\(minus)₹62,400.00", "+₹18,240.00", nil, nil, "+₹500.00"])
        XCTAssertEqual(insurer.activity[2].symbol, "calendar")
        XCTAssertEqual(insurer.offers.map(\.title), ["Health top-up", "Critical illness rider", "Wellness rewards"])
        XCTAssertEqual(insurer.offers[0].text, "₹1 crore extra cover from ₹1,499 a month")
    }

    func testAMCContent() {
        let amc = BankingContent.of(.amc, firstName: "Asha")
        XCTAssertEqual(amc.heroLabel, "Portfolio value")
        XCTAssertEqual(amc.heroAmount, "₹3,48,25,310.75")
        XCTAssertEqual(amc.heroSub, "+₹42,18,420.10 (13.8%) all time")
        XCTAssertEqual(amc.actions.map(\.title), ["Invest", "Start SIP", "Redeem", "Statements"])
        XCTAssertEqual(amc.activity.map(\.title), [
            "SIP · Flexi Cap Fund", "Dividend · Balanced Advantage", "Redemption · Liquid Fund", "SIP · Midcap Fund",
            "Lump sum · Index Fund",
        ])
        XCTAssertEqual(amc.activity.compactMap(\.amountText),
                       ["\(minus)₹50,000.00", "+₹1,24,000.00", "+₹10,00,000.00", "\(minus)₹25,000.00", "\(minus)₹25,00,000.00"])
        XCTAssertEqual(amc.offers.map(\.title), ["New fund offer: Midcap Opportunities", "Tax saver (ELSS)", "Step-up SIP"])
    }

    func testPaymentsContentShowsTheCustomersUPIId() {
        let payments = BankingContent.of(.payments, firstName: "Asha")
        XCTAssertEqual(payments.heroLabel, "Linked bank balance")
        XCTAssertEqual(payments.heroAmount, "₹1,32,48,900.00")
        XCTAssertEqual(payments.heroSub, "UPI ID: asha@onfipay")
        XCTAssertEqual(payments.actions.map(\.title), ["Scan & pay", "Pay contacts", "Recharge", "Bills"])
        XCTAssertEqual(payments.activity.compactMap(\.amountText),
                       ["\(minus)₹30.00", "+₹500.00", "\(minus)₹299.00", "+₹25.00", "\(minus)₹1,840.00"])
        XCTAssertEqual(payments.offers.map(\.title), ["10% cashback on bills", "Refer and earn", "Wallet top-up bonus"])
    }

    // MARK: Build configuration

    func testSessionServerURLConfiguration() {
        XCTAssertNil(AppConfig.resolve(launchArgument: nil, infoPlist: nil))
        XCTAssertNil(AppConfig.resolve(launchArgument: nil, infoPlist: ""))
        XCTAssertNil(AppConfig.resolve(launchArgument: nil, infoPlist: "$(CONSENZY_SESSION_SERVER_URL)"))
        XCTAssertEqual(AppConfig.resolve(launchArgument: nil, infoPlist: " https://demo.example/o/acme "), "https://demo.example/o/acme")
        XCTAssertEqual(AppConfig.resolve(launchArgument: "http://localhost:8787", infoPlist: "https://x.example"), "http://localhost:8787")
        XCTAssertEqual(AppConfig.resolve(launchArgument: "  ", infoPlist: "https://x.example"), "https://x.example")
    }

    @MainActor
    func testDefaultModeFollowsTheConfiguredURL() {
        let configured = AppState(configuredSessionServerURL: "https://demo.example/o/acme")
        XCTAssertEqual(configured.mode, .sessionServer)
        XCTAssertEqual(configured.sessionServerURL, "https://demo.example/o/acme")

        let unconfigured = AppState(configuredSessionServerURL: nil)
        XCTAssertEqual(unconfigured.mode, .inAppDemo)
        XCTAssertEqual(unconfigured.sessionServerURL, "http://localhost:8787")
        XCTAssertEqual(unconfigured.organization, .fallback)
    }

    // MARK: Rights forms

    func testRightsRowsInOrder() {
        XCTAssertEqual(RightsKind.allCases.map(\.title), [
            "Get a copy of my data", "Correct my details", "Erase my data", "Raise a grievance", "Nominate someone",
        ])
        XCTAssertEqual(RightsKind.allCases.map(\.testID),
                       ["rights-access", "rights-correction", "rights-erasure", "rights-grievance", "rights-nomination"])
    }

    func testFieldKeyAndPhoneNormalisation() {
        XCTAssertEqual(RightsFormInput.fieldKey("Address line 1"), "address_line_1")
        XCTAssertEqual(RightsFormInput.fieldKey("  E-mail "), "e_mail")
        XCTAssertEqual(RightsFormInput.fieldKey("address_line1"), "address_line1")
        XCTAssertEqual(RightsFormInput.fieldKey("1st line"), "field_1st_line")
        XCTAssertEqual(RightsFormInput.fieldKey("!!!"), "")
        XCTAssertEqual(RightsFormInput.e164("98123 45678"), "+919812345678")
        XCTAssertEqual(RightsFormInput.e164("+91 98123-45678"), "+919812345678")
        XCTAssertEqual(RightsFormInput.e164("09812345678"), "+919812345678")
        XCTAssertEqual(RightsFormInput.e164("919812345678"), "+919812345678")
    }

    func testRequiredFields() {
        var input = RightsFormInput()
        XCTAssertTrue(input.isComplete(for: .access)) // note optional
        XCTAssertTrue(input.isComplete(for: .erasure)) // reason optional
        XCTAssertFalse(input.isComplete(for: .correction))
        XCTAssertFalse(input.isComplete(for: .grievance))
        XCTAssertFalse(input.isComplete(for: .nomination))

        input.fieldName = "Address line 1"
        XCTAssertFalse(input.isComplete(for: .correction)) // new value still missing
        input.newValue = "12 MG Road"
        XCTAssertTrue(input.isComplete(for: .correction))

        input.grievance = "   "
        XCTAssertFalse(input.isComplete(for: .grievance))
        input.grievance = "My request is late"
        XCTAssertTrue(input.isComplete(for: .grievance))

        input.nomineeName = "Meera Rao"
        input.relationship = "Sister"
        XCTAssertFalse(input.isComplete(for: .nomination)) // needs an email or a phone
        input.nomineeEmail = "meera@example.com"
        XCTAssertTrue(input.isComplete(for: .nomination))
    }

    func testSubmissionsAreTheSDKsTypedRequests() throws {
        var input = RightsFormInput()
        XCTAssertEqual(input.submission(for: .access), .access(AccessDetails(note: nil)))
        XCTAssertEqual(input.submission(for: .erasure), .erasure(ErasureDetails(reason: nil)))
        input.note = " Everything "
        XCTAssertEqual(input.submission(for: .access), .access(AccessDetails(note: "Everything")))
        input.fieldName = "Address line 1"
        input.newValue = "12 MG Road"
        XCTAssertEqual(input.submission(for: .correction),
                       .correction(CorrectionDetails(fields: ["address_line_1": .string("12 MG Road")])))
        input.nomineeName = "Meera Rao"
        input.relationship = "Sister"
        input.nomineePhone = "98123 45678"
        let nomination = input.submission(for: .nomination)
        XCTAssertEqual(nomination, .nomination(NominationDetails(
            nomineeName: "Meera Rao", nomineeEmail: nil, nomineePhone: "+919812345678", relationship: "Sister"
        )))
        XCTAssertNoThrow(try nomination.validate())
        XCTAssertNoThrow(try input.submission(for: .correction).validate())
    }

    // MARK: Requests and dates

    func testRequestDisplay() {
        XCTAssertEqual(RequestDisplay.statusTone(.received), .neutral)
        XCTAssertEqual(RequestDisplay.statusTone(.inProgress), .warning)
        XCTAssertEqual(RequestDisplay.statusTone(.completed), .success)
        XCTAssertEqual(RequestDisplay.statusTone(.rejected), .danger)
        XCTAssertEqual(RequestDisplay.statusTone(.withdrawn), .danger)
        XCTAssertEqual(RequestDisplay.statusLabel(.inProgress), "In progress")
        XCTAssertEqual(RequestDisplay.channelText(.whatsapp), "via WhatsApp")
        XCTAssertEqual(RequestDisplay.channelText(.app), "via app")
        XCTAssertEqual(RequestDisplay.typeTitle(.erasure), "Erasure")
        XCTAssertEqual(humanizedCategory("device_id"), "Device id")
    }

    func testDates() {
        let utc = TimeZone(identifier: "UTC")!
        XCTAssertEqual(DisplayDate.dayMonthYear(Date(timeIntervalSince1970: 0), timeZone: utc), "1 Jan 1970")
        let fifthSeptember = ISO8601.parse("2026-09-05T10:30:00Z")!
        XCTAssertEqual(DisplayDate.dayMonthYear(fifthSeptember, timeZone: utc), "5 Sep 2026")
        XCTAssertEqual(DisplayDate.dayMonthYearTime(fifthSeptember, timeZone: utc), "5 Sep 2026, 10:30")
    }
}
