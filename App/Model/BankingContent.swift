// The fake banking content for each `re_type`: hero balance, quick actions, recent activity and offers. All of it is
// fictional and lives in the app; only consent, preferences and rights requests go to Consenzy. Every app in the demo
// set shows exactly these values (see DESIGN.md, section 3).

import Foundation

/// Indian rupee amounts with Indian digit grouping: `₹1,24,560.50`.
enum INR {
    /// `paise` → "₹1,24,560.50" (or "₹1,24,560" with `showPaise: false`). The sign is dropped; see `signed`.
    static func format(paise: Int64, showPaise: Bool = true) -> String {
        let magnitude = paise.magnitude
        var text = "₹" + group(String(magnitude / 100))
        if showPaise {
            let fraction = magnitude % 100
            text += "." + (fraction < 10 ? "0" : "") + String(fraction)
        }
        return text
    }

    /// Credits with "+", debits with "−" (U+2212 MINUS SIGN): "+₹85,000.00", "−₹486.00".
    static func signed(paise: Int64) -> String {
        (paise < 0 ? "\u{2212}" : "+") + format(paise: paise)
    }

    /// "12456050" → "1,24,56,050": the last three digits, then groups of two.
    static func group(_ digits: String) -> String {
        guard digits.count > 3 else { return digits }
        var head = Substring(digits.dropLast(3))
        var groups = [String(digits.suffix(3))]
        while head.count > 2 {
            groups.insert(String(head.suffix(2)), at: 0)
            head = head.dropLast(2)
        }
        if !head.isEmpty { groups.insert(String(head), at: 0) }
        return groups.joined(separator: ",")
    }
}

struct QuickAction: Hashable, Sendable {
    let title: String
    /// SF Symbol.
    let symbol: String
}

struct ActivityItem: Hashable, Sendable {
    let title: String
    let when: String
    /// Signed paise; nil for rows without an amount (e.g. "Policy renewed").
    let amountPaise: Int64?

    var isCredit: Bool { (amountPaise ?? 0) > 0 }
    var amountText: String? { amountPaise.map(INR.signed(paise:)) }
    /// Arrow down-left for credits, up-right for debits, a calendar for rows without an amount.
    var symbol: String {
        guard let amountPaise else { return "calendar" }
        return amountPaise > 0 ? "arrow.down.left" : "arrow.up.right"
    }
}

struct Offer: Hashable, Sendable {
    let title: String
    let text: String
    /// SF Symbol.
    let symbol: String
}

struct BankingContent: Equatable, Sendable {
    let heroLabel: String
    let heroAmountPaise: Int64
    let heroShowsPaise: Bool
    let heroSub: String
    let actions: [QuickAction]
    let activity: [ActivityItem]
    let offers: [Offer]

    var heroAmount: String { INR.format(paise: heroAmountPaise, showPaise: heroShowsPaise) }

    /// The demo customers are wealthy, so most heroes run to crores; the Payments hero is the linked bank account
    /// because RBI caps prepaid wallets at ₹2 lakh.
    /// - Parameter firstName: the signed-in customer's first name (the Payments hero shows their UPI ID).
    static func of(_ type: REType, firstName: String) -> BankingContent {
        switch type {
        case .bank:
            return BankingContent(
                heroLabel: "Savings account ••4821", heroAmountPaise: 2_458_056_050, heroShowsPaise: true,
                heroSub: "Available balance",
                actions: [
                    QuickAction(title: "Send money", symbol: "arrow.up.right"),
                    QuickAction(title: "Pay bills", symbol: "list.bullet.rectangle.portrait"),
                    QuickAction(title: "Cards", symbol: "creditcard"),
                    QuickAction(title: "Statements", symbol: "doc.text"),
                ],
                activity: [
                    ActivityItem(title: "Salary credit", when: "25 Nov", amountPaise: 125_000_000),
                    ActivityItem(title: "Food order", when: "Today", amountPaise: -48_600),
                    ActivityItem(title: "Electricity bill", when: "24 Nov", amountPaise: -214_000),
                    ActivityItem(title: "UPI to Ravi", when: "23 Nov", amountPaise: -120_000),
                    ActivityItem(title: "Interest credit", when: "21 Nov", amountPaise: 16_231_240),
                ],
                offers: [
                    Offer(title: "Pre-approved personal loan",
                          text: "Up to ₹50,00,000 at 10.5% p.a., money in your account in minutes", symbol: "banknote"),
                    Offer(title: "Cashback credit card", text: "5% back on groceries and bills, no joining fee", symbol: "creditcard"),
                    Offer(title: "Fixed deposit at 7.4%", text: "444-day deposit, start with ₹1,00,000", symbol: "building.columns"),
                ]
            )
        case .nbfc:
            return BankingContent(
                heroLabel: "Home loan ••7710", heroAmountPaise: 1_184_580_000, heroShowsPaise: true,
                heroSub: "Outstanding · next EMI ₹1,12,450 on 5 Dec",
                actions: [
                    QuickAction(title: "Pay EMI", symbol: "calendar"),
                    QuickAction(title: "Loan statement", symbol: "doc.text"),
                    QuickAction(title: "Top-up loan", symbol: "plus.circle"),
                    QuickAction(title: "Foreclose", symbol: "lock.open"),
                ],
                activity: [
                    ActivityItem(title: "EMI paid", when: "5 Nov", amountPaise: -11_245_000),
                    ActivityItem(title: "EMI paid", when: "5 Oct", amountPaise: -11_245_000),
                    ActivityItem(title: "Part prepayment", when: "18 Sep", amountPaise: -100_000_000),
                    ActivityItem(title: "Loan disbursed", when: "2 Jul", amountPaise: 1_500_000_000),
                    ActivityItem(title: "Processing fee", when: "2 Jul", amountPaise: -2_950_000),
                ],
                offers: [
                    Offer(title: "Top-up loan", text: "Up to ₹25,00,000 more on your current loan, same EMI date",
                          symbol: "arrow.up.circle"),
                    Offer(title: "Gold loan at 0.9% a month", text: "Cash against gold in 30 minutes at a branch near you",
                          symbol: "star.circle"),
                    Offer(title: "Business loan", text: "Up to ₹2,00,00,000 for your business", symbol: "briefcase"),
                ]
            )
        case .insurer:
            return BankingContent(
                heroLabel: "Term life cover", heroAmountPaise: 5_000_000_000, heroShowsPaise: false,
                heroSub: "Policy ••5521 · premium ₹62,400 due 12 Jan",
                actions: [
                    QuickAction(title: "Pay premium", symbol: "creditcard"),
                    QuickAction(title: "File a claim", symbol: "doc.badge.plus"),
                    QuickAction(title: "Policy documents", symbol: "folder"),
                    QuickAction(title: "Add nominee", symbol: "person.badge.plus"),
                ],
                activity: [
                    ActivityItem(title: "Premium paid", when: "12 Jan", amountPaise: -6_240_000),
                    ActivityItem(title: "Claim settled", when: "3 Dec", amountPaise: 1_824_000),
                    ActivityItem(title: "Health check-up booked", when: "28 Nov", amountPaise: nil),
                    ActivityItem(title: "Policy renewed", when: "12 Jan", amountPaise: nil),
                    ActivityItem(title: "Wellness reward", when: "20 Nov", amountPaise: 50_000),
                ],
                offers: [
                    Offer(title: "Health top-up", text: "₹1 crore extra cover from ₹1,499 a month", symbol: "cross.case"),
                    Offer(title: "Critical illness rider", text: "Lump sum on diagnosis of 34 illnesses", symbol: "heart.text.square"),
                    Offer(title: "Wellness rewards", text: "Walk 8,000 steps a day, save up to 10% on renewal", symbol: "figure.walk"),
                ]
            )
        case .amc:
            return BankingContent(
                heroLabel: "Portfolio value", heroAmountPaise: 3_482_531_075, heroShowsPaise: true,
                heroSub: "+₹42,18,420.10 (13.8%) all time",
                actions: [
                    QuickAction(title: "Invest", symbol: "plus"),
                    QuickAction(title: "Start SIP", symbol: "repeat"),
                    QuickAction(title: "Redeem", symbol: "arrow.down.left"),
                    QuickAction(title: "Statements", symbol: "doc.text"),
                ],
                activity: [
                    ActivityItem(title: "SIP · Flexi Cap Fund", when: "5 Nov", amountPaise: -5_000_000),
                    ActivityItem(title: "Dividend · Balanced Advantage", when: "1 Nov", amountPaise: 12_400_000),
                    ActivityItem(title: "Redemption · Liquid Fund", when: "20 Oct", amountPaise: 100_000_000),
                    ActivityItem(title: "SIP · Midcap Fund", when: "5 Oct", amountPaise: -2_500_000),
                    ActivityItem(title: "Lump sum · Index Fund", when: "12 Sep", amountPaise: -250_000_000),
                ],
                offers: [
                    Offer(title: "New fund offer: Midcap Opportunities", text: "Open till 15 Dec, start with ₹500",
                          symbol: "chart.line.uptrend.xyaxis"),
                    Offer(title: "Tax saver (ELSS)", text: "Save up to ₹46,800 in tax under section 80C", symbol: "percent"),
                    Offer(title: "Step-up SIP", text: "Raise your SIP 10% a year automatically", symbol: "arrow.up.right.circle"),
                ]
            )
        case .payments:
            return BankingContent(
                heroLabel: "Linked bank balance", heroAmountPaise: 1_324_890_000, heroShowsPaise: true,
                heroSub: "UPI ID: \(Names.upiId(firstName: firstName))",
                actions: [
                    QuickAction(title: "Scan & pay", symbol: "qrcode.viewfinder"),
                    QuickAction(title: "Pay contacts", symbol: "person.2"),
                    QuickAction(title: "Recharge", symbol: "iphone"),
                    QuickAction(title: "Bills", symbol: "list.bullet.rectangle.portrait"),
                ],
                activity: [
                    ActivityItem(title: "Paid to Tea stall", when: "Today", amountPaise: -3_000),
                    ActivityItem(title: "Received from Ravi", when: "Today", amountPaise: 50_000),
                    ActivityItem(title: "Mobile recharge", when: "26 Nov", amountPaise: -29_900),
                    ActivityItem(title: "Cashback", when: "26 Nov", amountPaise: 2_500),
                    ActivityItem(title: "Electricity bill", when: "24 Nov", amountPaise: -184_000),
                ],
                offers: [
                    Offer(title: "10% cashback on bills", text: "Up to ₹100 on your next electricity or gas bill", symbol: "percent"),
                    Offer(title: "Refer and earn", text: "₹100 for you and a friend on their first payment", symbol: "person.2"),
                    Offer(title: "Wallet top-up bonus", text: "Add ₹2,000, get ₹50 back", symbol: "wallet.pass"),
                ]
            )
        }
    }
}
