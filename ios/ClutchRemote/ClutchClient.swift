import Foundation

/// Talks to Clutch on the Mac: pairing, the live state stream and commands.
/// Same API as the web remote (remote.js): POST /api/pair, GET /api/events, POST /api/cmd.
@MainActor
final class ClutchClient: ObservableObject {
    @Published private(set) var base: URL?
    @Published private(set) var macName: String?
    @Published private(set) var token: String?
    @Published private(set) var state = RemoteState()
    @Published private(set) var hasState = false
    @Published private(set) var connected = false
    /// Set when the Mac signed this phone out (Unpair all in Clutch's settings)
    @Published var notice: String?

    var paired: Bool { base != nil && token != nil }

    private var stream: Task<Void, Never>?
    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        // Give up on a connection that goes quiet for 35 s. Clutch pings the event stream every
        // 15 s, so a live one never gets close; a stuck one (an attempt lost on the Wi-Fi) no
        // longer keeps "Can't reach Clutch" up for an hour after Clutch is back.
        c.timeoutIntervalForRequest = 35
        c.waitsForConnectivity = false
        return URLSession(configuration: c)
    }()

    init() {
        base = UserDefaults.standard.url(forKey: "clutch.base")
        macName = UserDefaults.standard.string(forKey: "clutch.name")
        token = Keychain.get("token")
    }

    // MARK: Pairing

    struct Failure: LocalizedError { let message: String; var errorDescription: String? { message } }

    func pair(with url: URL, name: String?, code: String) async throws {
        var req = URLRequest(url: url.appending(path: "api/pair"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 10
        req.httpBody = try JSONSerialization.data(withJSONObject: ["code": code, "name": "the iPhone app"])
        let data: Data, resp: URLResponse
        do { (data, resp) = try await session.data(for: req) }
        catch { throw Failure(message: "Can’t reach Clutch. Check that your iPhone is on the same Wi-Fi as your Mac.") }
        let body = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        guard (resp as? HTTPURLResponse)?.statusCode == 200, let t = body?["token"] as? String else {
            throw Failure(message: body?["error"] as? String ?? "Couldn’t pair. Try again.")
        }
        base = url; macName = name; token = t
        UserDefaults.standard.set(url, forKey: "clutch.base")
        UserDefaults.standard.set(name, forKey: "clutch.name")
        Keychain.set("token", t)
        notice = nil
        connect()
    }

    /// Signs this iPhone out on the Mac too (so another phone can pair), then forgets it here
    func unpair() {
        if let base, let token {
            var req = URLRequest(url: base.appendingPathComponent("api/unpair"))
            req.httpMethod = "POST"
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.timeoutInterval = 5
            Task { _ = try? await URLSession.shared.data(for: req) }
        }
        disconnect()
        token = nil
        Keychain.set("token", nil)
        state = RemoteState(); hasState = false
    }

    // MARK: Live state

    func connect() {
        guard paired else { return }
        stream?.cancel()
        stream = Task { [weak self] in await self?.run() }
    }

    func disconnect() {
        stream?.cancel(); stream = nil
        connected = false
    }

    private func run() async {
        while !Task.isCancelled {
            guard let base, let token,
                  var comps = URLComponents(url: base.appending(path: "api/events"), resolvingAgainstBaseURL: false)
            else { return }
            comps.queryItems = [URLQueryItem(name: "t", value: token)]
            guard let url = comps.url else { return }
            do {
                // Quick check first: is Clutch there? Fails within 4 s, so retries stay quick.
                var probe = URLRequest(url: base.appending(path: "api/state"))
                probe.timeoutInterval = 4
                probe.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                let (_, pr) = try await session.data(for: probe)
                let ps = (pr as? HTTPURLResponse)?.statusCode ?? 0
                if ps == 401 { signedOut(); return }
                guard ps == 200 else { throw URLError(.badServerResponse) }
                let (bytes, resp) = try await session.bytes(for: URLRequest(url: url))
                let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if status == 401 { signedOut(); return }
                if status == 200 {
                    for try await line in bytes.lines {
                        guard line.hasPrefix("data: "), let d = line.dropFirst(6).data(using: .utf8),
                              let s = try? JSONDecoder().decode(RemoteState.self, from: d) else { continue }
                        state = s; hasState = true; connected = true
                    }
                }
            } catch {}
            connected = false
            try? await Task.sleep(for: .seconds(2))   // Clutch closed or Wi-Fi dropped: try again
        }
    }

    private func signedOut() {
        unpair()
        notice = "Clutch signed this iPhone out. Pair again to keep using the remote."
    }

    // MARK: Commands

    /// Sends a command; returns an error message to show, or nil
    @discardableResult
    func send(_ cmd: Command) async -> String? {
        guard let base, let token else { return "Not paired" }
        var req = URLRequest(url: base.appending(path: "api/cmd"))
        req.httpMethod = "POST"
        req.timeoutInterval = 8
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.httpBody = try? JSONEncoder().encode(cmd)
        do {
            let (data, resp) = try await session.data(for: req)
            let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if status == 401 { signedOut(); return nil }
            if status != 200 {
                let body = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
                return body?["error"] as? String ?? "Clutch didn’t accept that"
            }
            return nil
        } catch { return "Can’t reach Clutch" }
    }

    /// "10.0.0.5", "my-mac.local" or "http://my-mac.local:8787" -> a base URL
    static func address(from text: String) -> URL? {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        if !s.contains("://") { s = "http://" + s }
        guard var c = URLComponents(string: s), c.host != nil else { return nil }
        if c.port == nil { c.port = 8787 }
        c.path = ""; c.query = nil
        return c.url
    }
}
