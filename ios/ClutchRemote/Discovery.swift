import Foundation

/// Finds Clutch on the Wi-Fi. Clutch announces itself as "_clutch._tcp" (see remote.js).
final class Discovery: NSObject, ObservableObject, NetServiceBrowserDelegate, NetServiceDelegate {
    struct Mac: Identifiable, Hashable {
        let name: String
        let url: URL
        var id: String { name }
    }

    @Published private(set) var macs: [Mac] = []
    @Published private(set) var searching = false

    private var browser: NetServiceBrowser?
    private var pending: [NetService] = []

    func start() {
        guard browser == nil else { return }
        let b = NetServiceBrowser()
        b.delegate = self
        browser = b
        searching = true
        b.searchForServices(ofType: "_clutch._tcp.", inDomain: "local.")
    }

    func stop() {
        browser?.stop()
        browser = nil
        pending.forEach { $0.stop() }
        pending.removeAll()
        searching = false
    }

    // MARK: Browsing

    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        service.delegate = self
        pending.append(service)
        service.resolve(withTimeout: 5)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        macs.removeAll { $0.name == service.name }
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        searching = false
    }

    // MARK: Resolving to an address

    func netServiceDidResolveAddress(_ sender: NetService) {
        defer { pending.removeAll { $0 == sender } }
        // The .local name (e.g. "Pranavs-MacBook-Air.local.") works for plain HTTP on the
        // home network, which the app allows with NSAllowsLocalNetworking
        guard let host = sender.hostName?.trimmingCharacters(in: CharacterSet(charactersIn: ".")),
              sender.port > 0,
              let url = URL(string: "http://\(host):\(sender.port)") else { return }
        let mac = Mac(name: sender.name, url: url)
        if let i = macs.firstIndex(where: { $0.name == mac.name }) { macs[i] = mac } else { macs.append(mac) }
    }

    func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
        pending.removeAll { $0 == sender }
    }
}
