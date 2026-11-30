// "Open an account": the on-device checks (same rules and messages as the session server's `parseSignup`) and the
// `POST /signup` contract: URL (keeping an `/o/<slug>` path), JSON body, the 201 answer and the plain `detail` of a
// refusal. A stub `URLProtocol` plays the session server, so nothing leaves the process.

import Foundation
import OnFinanceConsenzy
import XCTest
@testable import ConsenzyExample

/// Answers every request with a canned response and remembers the last request and its body.
final class SignupStubProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var response: (status: Int, body: String) = (201, "{}")
    private static var captured: (request: URLRequest, body: Data)?

    static func answer(_ status: Int, _ body: String) {
        lock.lock()
        defer { lock.unlock() }
        response = (status, body)
        captured = nil
    }

    static var last: (request: URLRequest, body: Data)? {
        lock.lock()
        defer { lock.unlock() }
        return captured
    }

    static func makeURLSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SignupStubProtocol.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var body = request.httpBody ?? Data()
        if body.isEmpty, let stream = request.httpBodyStream {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let read = stream.read(&buffer, maxLength: buffer.count)
                if read <= 0 { break }
                body.append(buffer, count: read)
            }
            stream.close()
        }
        Self.lock.lock()
        Self.captured = (request, body)
        let answer = Self.response
        Self.lock.unlock()
        let http = HTTPURLResponse(url: request.url!, statusCode: answer.status, httpVersion: "HTTP/1.1",
                                   headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(answer.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

final class SignupTests: XCTestCase {
    private let server = URL(string: "https://sessions.example.com/o/onfi-demo-bank")!

    private func form(name: String = "Meera Rao", phone: String = "98123 45678", email: String = "",
                      language: Language = .english) -> SignupForm {
        var form = SignupForm()
        form.fullName = name
        form.phone = phone
        form.email = email
        form.language = language
        return form
    }

    private func json(_ data: Data) throws -> [String: String] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: String])
    }

    // MARK: On-device checks

    func testValidationMessagesMatchTheServer() {
        XCTAssertEqual(SignupForm().problems(), [
            .name: "Enter your full name.",
            .phone: "Enter a 10-digit Indian mobile number.",
        ])
        XCTAssertEqual(SignupForm().firstProblem, "Enter your full name.")
        XCTAssertEqual(form(name: "   ").problems()[.name], "Enter your full name.")
        XCTAssertEqual(form(name: String(repeating: "a", count: 201)).problems()[.name],
                       "Your name must be 200 characters or fewer.")
        XCTAssertNil(form(name: String(repeating: "a", count: 200)).problems()[.name])

        for bad in ["", "12345", "5812345678", "98123456789", "981234567a", "+1 9812345678", "+91 58123 45678"] {
            XCTAssertEqual(form(phone: bad).problems()[.phone], "Enter a 10-digit Indian mobile number.", bad)
        }
        for good in ["9812345678", "98123 45678", "98123-45678", "+91 98123 45678", "09812345678", "6000000000"] {
            XCTAssertNil(form(phone: good).problems()[.phone], good)
        }

        for bad in ["meera", "meera@", "@example.com", "meera@example", "meera@.com", "meera@example.", "me era@example.com",
                    "meera@@example.com"] {
            XCTAssertEqual(form(email: bad).problems()[.email], "Enter a valid email address, or leave it empty.", bad)
        }
        for good in ["", "   ", "meera@example.com", " meera.rao@mail.example.in "] {
            XCTAssertNil(form(email: good).problems()[.email], good)
        }

        XCTAssertEqual(form(phone: "123", email: "x").firstProblem, "Enter a 10-digit Indian mobile number.")
        XCTAssertTrue(form().problems().isEmpty)
        XCTAssertNil(form(phone: "123").request())
    }

    func testRequestBodyFromTheForm() {
        XCTAssertEqual(
            form(name: "  Meera   Rao ", phone: "98123 45678", email: " meera@example.com ", language: .hindi).request(),
            SignupRequest(fullName: "Meera Rao", phone: "9812345678", email: "meera@example.com", preferredLanguage: "hi")
        )
        XCTAssertEqual(
            form().request(),
            SignupRequest(fullName: "Meera Rao", phone: "9812345678", email: nil, preferredLanguage: "en")
        )
        XCTAssertEqual(SignupForm.nationalNumber("+919812345678"), "9812345678")
        XCTAssertEqual(SignupForm.nationalNumber("09812345678"), "9812345678")
    }

    // MARK: POST /signup

    func testSignupRequestURLAndBody() throws {
        let client = SessionServerClient(serverURL: server, urlSession: .shared)
        let withEmail = try client.signUpRequest(
            SignupRequest(fullName: "Meera Rao", phone: "9812345678", email: "meera@example.com", preferredLanguage: "hi")
        )
        XCTAssertEqual(withEmail.httpMethod, "POST")
        XCTAssertEqual(withEmail.url?.absoluteString, "https://sessions.example.com/o/onfi-demo-bank/signup")
        XCTAssertEqual(withEmail.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try json(XCTUnwrap(withEmail.httpBody)), [
            "full_name": "Meera Rao", "phone": "9812345678", "email": "meera@example.com", "preferred_language": "hi",
        ])

        let withoutEmail = try client.signUpRequest(form().request()!)
        XCTAssertEqual(try json(XCTUnwrap(withoutEmail.httpBody)), [
            "full_name": "Meera Rao", "phone": "9812345678", "preferred_language": "en",
        ]) // no "email" key at all
    }

    func testSignupCreatesACustomerWhoSignsInLikeALoginRow() async throws {
        SignupStubProtocol.answer(201, #"{"external_ref":"CUST-7KQ2MZ9A","label":"Meera Rao (new customer)","acts_through_guardian":false}"#)
        let client = SessionServerClient(serverURL: server, urlSession: SignupStubProtocol.makeURLSession())
        let customer = try await client.signUp(form(email: "meera@example.com").request()!)

        XCTAssertEqual(customer, DemoCustomer(externalRef: "CUST-7KQ2MZ9A", label: "Meera Rao (new customer)", actsThroughGuardian: false))
        XCTAssertEqual(Names.firstName(fromLabel: customer.label), "Meera")
        let sent = try XCTUnwrap(SignupStubProtocol.last)
        XCTAssertEqual(sent.request.url?.absoluteString, "https://sessions.example.com/o/onfi-demo-bank/signup")
        XCTAssertEqual(sent.request.httpMethod, "POST")
        XCTAssertEqual(try json(sent.body), [
            "full_name": "Meera Rao", "phone": "9812345678", "email": "meera@example.com", "preferred_language": "en",
        ])
    }

    func testRefusalsCarryTheServersPlainDetail() async throws {
        let client = SessionServerClient(serverURL: server, urlSession: SignupStubProtocol.makeURLSession())
        for (status, detail) in [
            (422, "Enter a 10-digit Indian mobile number."),
            (429, "too many new accounts on this server; restart it or raise MAX_SIGNUPS"),
            (502, "this server's key cannot create customers (it needs config:write)"),
        ] {
            let body = String(data: try JSONSerialization.data(withJSONObject: ["detail": detail]), encoding: .utf8)!
            SignupStubProtocol.answer(status, body)
            do {
                _ = try await client.signUp(form().request()!)
                XCTFail("expected \(status)")
            } catch let error as SessionServerError {
                XCTAssertEqual(error, SessionServerError(status: status, detail: detail))
            }
        }
    }

    func testInAppDemoCannotOpenAccounts() async throws {
        let backend = DemoBackend()
        let client = SessionServerClient(serverURL: backend.baseURL, urlSession: backend.makeURLSession())
        do {
            _ = try await client.signUp(form().request()!)
            XCTFail("expected 404")
        } catch let error as SessionServerError {
            XCTAssertEqual(error.status, 404)
        }
    }
}
