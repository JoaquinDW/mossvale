import Foundation
import Security
import MossvaleEngine

// MARK: - Configuration

/// Where the account and cloud save live (Neon Auth + the `cloud` Neon Function). Set in Config/Brand.xcconfig.
enum CloudConfig {
    static var authURL: URL? { url("MVAuthURL") }
    static var apiURL: URL? { url("MVCloudURL") }
    /// Neon Auth wants an Origin on sign-in; the app uses the cloud function's origin, registered as a trusted domain.
    static var origin: String? {
        guard let u = apiURL, let scheme = u.scheme, let host = u.host else { return nil }
        return "\(scheme)://\(host)"
    }
    static var isConfigured: Bool { authURL != nil && apiURL != nil }

    private static func url(_ key: String) -> URL? {
        guard let s = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              s.hasPrefix("https://"), let u = URL(string: s.hasSuffix("/") ? String(s.dropLast()) : s) else { return nil }
        return u
    }
}

// MARK: - Keychain (the session cookie only)

enum Keychain {
    private static let service = "com.mossvale.account"

    static func read(_ key: String) -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecAttrAccount as String: key, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    static func write(_ key: String, _ value: String?) {
        let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                   kSecAttrAccount as String: key]
        SecItemDelete(base as CFDictionary)
        guard let value, let d = value.data(using: .utf8) else { return }
        var add = base
        add[kSecValueData as String] = d
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }
}

// MARK: - Wire types

/// What the cloud holds, without the farm itself.
struct CloudSummary: Equatable, Decodable {
    var playerId: String
    var totalActions: Int
    var savedAt: Double
    var updatedAt: Double
    var appVersion: String?
}

struct CloudSave: Decodable {
    var playerId: String
    var totalActions: Int
    var savedAt: Double
    var updatedAt: Double
    var appVersion: String?
    var data: String
    var summary: CloudSummary { CloudSummary(playerId: playerId, totalActions: totalActions, savedAt: savedAt, updatedAt: updatedAt, appVersion: appVersion) }
}

enum CloudError: Error, Equatable {
    case notConfigured, offline, signedOut, badCode, invalidEmail, tooManyTries, server(Int), unreadable
    /// The cloud has a farm with more progress than the one being uploaded.
    case conflict(CloudSummary?)

    var message: String {
        switch self {
        case .notConfigured: return L("cloud.err.config")
        case .offline: return L("cloud.err.offline")
        case .signedOut: return L("cloud.err.signedOut")
        case .badCode: return L("cloud.err.code")
        case .invalidEmail: return L("cloud.err.email")
        case .tooManyTries: return L("cloud.err.tries")
        case .server(426): return L("cloud.err.update")
        case .server: return L("cloud.err.server")
        case .unreadable: return L("cloud.err.unreadable")
        case .conflict: return L("cloud.conflict.title")
        }
    }
}

// MARK: - Account + cloud client

/// The optional account: sign in with a code sent by email (no password), then the farm is copied to the cloud.
/// The game never needs it; everything works offline and signed out.
@MainActor @Observable final class Account {
    enum Phase: Equatable { case signedOut, codeSent(String), signedIn }

    private(set) var phase: Phase = .signedOut
    private(set) var email: String? = UserDefaults.standard.string(forKey: "mv.account.email")
    var busy = false
    /// The last thing that went wrong, said plainly (shown in the account sheet).
    var error: String?
    /// The cloud copy has more progress than this phone's: the player chooses which one to keep.
    var conflict: CloudSummary?
    private(set) var lastSyncedAt: Date? = UserDefaults.standard.object(forKey: "mv.cloud.syncedAt") as? Date
    /// Admins (rows in the backend's `admins` table) get the developer tools in any build.
    private(set) var isAdmin = UserDefaults.standard.bool(forKey: "mv.account.admin")
    /// When an automatic upload was last tried (not persisted): uploads happen at most every ten minutes.
    var lastAttempt = Date.distantPast

    private var cookie: String? { didSet { Keychain.write("session", cookie) } }
    private var jwt: (token: String, exp: Date)?
    private let http: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.httpShouldSetCookies = false
        c.httpCookieAcceptPolicy = .never
        c.timeoutIntervalForRequest = 20
        c.waitsForConnectivity = false
        return URLSession(configuration: c)
    }()

    init() {
        cookie = Keychain.read("session")
        if cookie != nil { phase = .signedIn }
    }

    var isSignedIn: Bool { phase == .signedIn }

    // MARK: Sign in

    func sendCode(to raw: String) async {
        let mail = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard mail.contains("@"), mail.contains("."), mail.count <= 254 else { error = CloudError.invalidEmail.message; return }
        await run {
            let (_, res) = try await self.auth("POST", "/email-otp/send-verification-otp", json: ["email": mail, "type": "sign-in"])
            try self.check(res, badRequest: .invalidEmail)
            self.phase = .codeSent(mail)
        }
    }

    func verify(code raw: String) async -> Bool {
        guard case .codeSent(let mail) = phase else { return false }
        let code = raw.filter(\.isNumber)
        guard code.count >= 4 else { error = CloudError.badCode.message; return false }
        var ok = false
        await run {
            let (_, res) = try await self.auth("POST", "/sign-in/email-otp", json: ["email": mail, "otp": code])
            try self.check(res, badRequest: .badCode)
            guard let c = Self.sessionCookie(res) else { throw CloudError.server(res.statusCode) }
            self.cookie = c
            self.jwt = nil
            self.email = mail
            UserDefaults.standard.set(mail, forKey: "mv.account.email")
            self.phase = .signedIn
            ok = true
        }
        return ok
    }

    func changeEmail() { phase = .signedOut; error = nil }

    #if DEBUG
    /// Dev aid (`-MVDebugCloudSignup 1`): a throwaway example.com account with a random password, so the cloud
    /// flow can be exercised in the simulator without an inbox. Same session cookie and tokens as the code sign-in.
    func debugSignUp() async {
        let mail = "mossvale-sim-\(UUID().uuidString.prefix(8).lowercased())@example.com"
        await run {
            let (_, res) = try await self.auth("POST", "/sign-up/email",
                                              json: ["email": mail, "password": UUID().uuidString, "name": "Simulator"])
            try self.check(res, badRequest: .invalidEmail)
            guard let c = Self.sessionCookie(res) else { throw CloudError.server(res.statusCode) }
            self.cookie = c; self.jwt = nil; self.email = mail
            UserDefaults.standard.set(mail, forKey: "mv.account.email")
            self.phase = .signedIn
        }
    }
    #endif

    func signOut() async {
        if let cookie { _ = try? await auth("POST", "/sign-out", json: [:], cookie: cookie) }
        forget()
    }

    /// Deletes the account and its cloud copy. The farm on this phone stays.
    func deleteAccount() async -> Bool {
        var ok = false
        await run {
            let (_, res) = try await self.api("DELETE", "/v1/account")
            guard res.statusCode == 204 else { throw CloudError.server(res.statusCode) }
            self.forget()
            ok = true
        }
        return ok
    }

    private func forget() {
        cookie = nil; jwt = nil; conflict = nil
        isAdmin = false; UserDefaults.standard.removeObject(forKey: "mv.account.admin")
        email = nil; lastSyncedAt = nil
        UserDefaults.standard.removeObject(forKey: "mv.account.email")
        UserDefaults.standard.removeObject(forKey: "mv.cloud.syncedAt")
        phase = .signedOut
    }

    /// Asks the backend who this is (quietly; keeps the last answer when offline).
    func refreshRole() async {
        guard isSignedIn, let (data, res) = try? await api("GET", "/v1/me"), res.statusCode == 200 else { return }
        struct Me: Decodable { var admin: Bool }
        guard let me = try? JSONDecoder().decode(Me.self, from: data) else { return }
        isAdmin = me.admin
        UserDefaults.standard.set(me.admin, forKey: "mv.account.admin")
    }

    // MARK: Cloud save

    /// The cloud copy, or nil when there is none yet.
    func download() async throws -> CloudSave? {
        let (data, res) = try await api("GET", "/v1/save")
        if res.statusCode == 404 { return nil }
        guard res.statusCode == 200 else { throw CloudError.server(res.statusCode) }
        guard let save = try? JSONDecoder().decode(CloudSave.self, from: data) else { throw CloudError.unreadable }
        return save
    }

    /// Uploads the farm. Throws `.conflict` when the cloud has more progress, unless `force`.
    func upload(_ s: GameState, appVersion: String, force: Bool = false) async throws {
        var copy = s
        copy.savedAt = copy.savedAt ?? .now
        let farm = String(decoding: try JSONEncoder().encode(copy), as: UTF8.self)
        let body: [String: Any] = ["playerId": s.playerID, "totalActions": s.totalActions,
                                   "savedAt": (copy.savedAt ?? .now).timeIntervalSince1970,
                                   "appVersion": appVersion, "data": farm, "force": force]
        let (data, res) = try await api("PUT", "/v1/save", json: body)
        switch res.statusCode {
        case 200:
            lastSyncedAt = .now
            UserDefaults.standard.set(lastSyncedAt, forKey: "mv.cloud.syncedAt")
        case 409:
            struct Refusal: Decodable { var cloud: CloudSummary? }
            throw CloudError.conflict((try? JSONDecoder().decode(Refusal.self, from: data))?.cloud)
        default:
            throw CloudError.server(res.statusCode)
        }
    }

    // MARK: HTTP

    /// Runs a step with the busy flag and turns failures into a sentence.
    private func run(_ body: @escaping () async throws -> Void) async {
        busy = true; error = nil
        defer { busy = false }
        do { try await body() } catch let e as CloudError { error = e.message } catch { self.error = CloudError.offline.message }
    }

    private func check(_ res: HTTPURLResponse, badRequest: CloudError) throws {
        switch res.statusCode {
        case 200..<300: return
        case 400, 401, 403: throw badRequest
        case 429: throw CloudError.tooManyTries
        default: throw CloudError.server(res.statusCode)
        }
    }

    private func auth(_ method: String, _ path: String, json: [String: Any]? = nil, cookie: String? = nil) async throws -> (Data, HTTPURLResponse) {
        guard let base = CloudConfig.authURL, let origin = CloudConfig.origin else { throw CloudError.notConfigured }
        var req = URLRequest(url: base.appendingPathComponent(path))
        req.httpMethod = method
        req.setValue(origin, forHTTPHeaderField: "Origin")
        if let cookie { req.setValue(cookie, forHTTPHeaderField: "Cookie") }
        if let json {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: json)
        }
        return try await send(req)
    }

    private func api(_ method: String, _ path: String, json: [String: Any]? = nil) async throws -> (Data, HTTPURLResponse) {
        guard let base = CloudConfig.apiURL else { throw CloudError.notConfigured }
        var req = URLRequest(url: base.appendingPathComponent(path))
        req.httpMethod = method
        req.setValue("Bearer \(try await token())", forHTTPHeaderField: "Authorization")
        if let json {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: json)
        }
        let out = try await send(req)
        if out.1.statusCode == 401 { jwt = nil }
        return out
    }

    private func send(_ req: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            let (d, r) = try await http.data(for: req)
            guard let h = r as? HTTPURLResponse else { throw CloudError.offline }
            return (d, h)
        } catch let e as CloudError { throw e } catch { throw CloudError.offline }
    }

    /// A short-lived JWT for the cloud function, minted from the session cookie (and cached until shortly before it expires).
    private func token() async throws -> String {
        if let jwt, jwt.exp.timeIntervalSinceNow > 60 { return jwt.token }
        guard let cookie else { throw CloudError.signedOut }
        let (data, res) = try await auth("GET", "/token", cookie: cookie)
        if res.statusCode == 401 { forget(); throw CloudError.signedOut }
        guard res.statusCode == 200 else { throw CloudError.server(res.statusCode) }
        if let renewed = Self.sessionCookie(res) { self.cookie = renewed }
        struct T: Decodable { var token: String }
        guard let t = try? JSONDecoder().decode(T.self, from: data).token else { throw CloudError.server(res.statusCode) }
        jwt = (t, Self.expiry(of: t) ?? .now.addingTimeInterval(600))
        return t
    }

    private static func sessionCookie(_ res: HTTPURLResponse) -> String? {
        guard let url = res.url else { return nil }
        let fields = res.allHeaderFields.reduce(into: [String: String]()) { d, kv in
            if let k = kv.key as? String, let v = kv.value as? String { d[k] = v }
        }
        return HTTPCookie.cookies(withResponseHeaderFields: fields, for: url)
            .first { $0.name.hasSuffix("session_token") && !$0.value.isEmpty }
            .map { "\($0.name)=\($0.value)" }
    }

    private static func expiry(of jwt: String) -> Date? {
        let parts = jwt.split(separator: ".")
        guard parts.count == 3 else { return nil }
        var b = String(parts[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b.count % 4 != 0 { b += "=" }
        guard let d = Data(base64Encoded: b), let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let exp = obj["exp"] as? Double else { return nil }
        return Date(timeIntervalSince1970: exp)
    }
}
