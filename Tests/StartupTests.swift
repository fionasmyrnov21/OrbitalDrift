import XCTest
@testable import OrbitalDrift

private final class StubProtocol: URLProtocol, @unchecked Sendable {
    static var reply: (URLRequest) throws -> (Int, String) = { _ in (500, "") }
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let (code, body) = try Self.reply(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() {}
}

final class StartupTests: XCTestCase {
    let parameters = EntryParameters(systemVersion: "18.6", language: "ru", deviceModel: "iphone14,6", country: "AE")

    func testSessionCookieRestoration() throws {
        let url = URL(string: "https://example.test")!
        let cookie = try XCTUnwrap(HTTPCookie.cookies(
            withResponseHeaderFields: ["Set-Cookie": "session=abc; Path=/; Secure; HttpOnly"],
            for: url).first)
        let restored = CookieSnapshot.decode(try CookieSnapshot.encode([cookie]))
        let value = try XCTUnwrap(restored.first)
        XCTAssertEqual(value.value, "abc")
        XCTAssertTrue(value.isSecure && value.isHTTPOnly && value.isSessionOnly)
        XCTAssertEqual(CookieSnapshot.missing(saved: restored, current: [cookie]).count, 0)
    }

    @MainActor private func model(_ defaults: UserDefaults) -> StartupViewModel {
        let config = RequestPolicy.configuration()
        config.protocolClasses = [StubProtocol.self]
        return StartupViewModel(store: EntryStore(storage: defaults),
                                client: EntryClient(session: URLSession(configuration: config)), parameters: parameters)
    }

    @MainActor func testStartupAndRestoredAddress() async {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data("corrupt".utf8), forKey: "savedEntry")
        let address = "https://example.test/a?x=1%2B2#fragment"
        StubProtocol.reply = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.timeoutInterval, 15)
            let components = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!
            XCTAssertEqual(components.host, "gtappinfo.site")
            XCTAssertEqual(components.path, "/ios-vdm-35/server.php")
            let item = try XCTUnwrap(components.queryItems?.first)
            XCTAssertEqual(item.name, "token")
            XCTAssertEqual(Data(base64Encoded: item.value ?? ""), Data("p=Bs2675kDjkb5Ga&os=18.6&lng=ru&devicemodel=iphone14,6&country=AE".utf8))
            return (200, "key#" + address)
        }
        let first = model(defaults)
        await first.start()
        XCTAssertEqual(first.route, .content(address))
        XCTAssertEqual(EntryStore(storage: defaults).load()?.token, "key")
        StubProtocol.reply = { _ in XCTFail("Unexpected repeat request"); return (500, "") }
        let next = model(defaults)
        XCTAssertEqual(next.route, .content(address))
        await next.start()
        first.openGame()
        await first.start()
        XCTAssertEqual(first.route, .game)
    }

    @MainActor func testFallbacksAllowNextLaunchToRetry() async {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        for (code, body) in [(200, " #https://example.test"), (200, "key#http://example.test"),
                             (200, "key#https:///"), (200, ""), (503, "key#https://example.test"), (0, "")] {
            StubProtocol.reply = { _ in
                if code == 0 { throw URLError(.timedOut) }
                return (code, body)
            }
            let startup = model(defaults)
            await startup.start()
            XCTAssertEqual(startup.route, .game)
            XCTAssertNil(EntryStore(storage: defaults).load())
        }
    }
}
