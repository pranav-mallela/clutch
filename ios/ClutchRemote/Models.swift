import Foundation

// What Clutch on the Mac sends (see remote.js and publishState in index.html)

struct RemoteState: Decodable, Equatable {
    var games: [Game] = []
    var cells: [Cell] = []
    var layout: String?
    var view: String?          // "speaker" (1 big) or "gallery" (equal); nil for one game or a free grid
    var grid: GridSpec?
    var aspect: Double?        // width / height of the Mac's window
    var maxGames: Int?
    var volume: Int?           // 0 to 100 for the game you're hearing; nil with no video, or from an older Clutch
    var windowOpen: Bool?      // Clutch's window on the Mac; nil from an older Clutch (treat as open)
    var mac: String?           // the Mac's name, for the header chip

    var shown: [Cell] { cells.filter(\.loaded) }
    /// Small games float on the big one, and Clutch says where each is (older ones don't)
    var floating: Bool { cells.count > 1 && cells.allSatisfy { $0.rect?.count == 4 } }
    var listening: Bool { cells.contains { $0.audio } }
    var macClosed: Bool { windowOpen == false }
}

struct Game: Decodable, Identifiable, Hashable {
    var espnId: String
    var state: String          // "pre", "in", "post"
    var status: String?
    var home: String?
    var away: String?
    var homeName: String?
    var awayName: String?
    var homeAbbr: String?
    var awayAbbr: String?
    var homeScore: String?
    var awayScore: String?
    var homeLogo: String?
    var awayLogo: String?
    var homeRecord: String?
    var awayRecord: String?

    var id: String { espnId }
    var isLive: Bool { state == "in" }
    var isFinal: Bool { state == "post" }
    var hasStarted: Bool { state != "pre" }

    func abbr(_ side: Side) -> String { (side == .home ? homeAbbr : awayAbbr) ?? "" }
    func score(_ side: Side) -> String { hasStarted ? ((side == .home ? homeScore : awayScore) ?? "") : "" }
    func record(_ side: Side) -> String { (side == .home ? homeRecord : awayRecord) ?? "" }
    func logo(_ side: Side) -> URL? { (side == .home ? homeLogo : awayLogo).flatMap(URL.init(string:)) }
    func name(_ side: Side) -> String { (side == .home ? homeName : awayName) ?? abbr(side) }

    /// The losing side of a finished game, drawn dimmer
    func loses(_ side: Side) -> Bool {
        guard isFinal, let a = Int(awayScore ?? ""), let h = Int(homeScore ?? "") else { return false }
        return side == .home ? h < a : a < h
    }

    enum Side { case away, home }
}

struct Cell: Decodable, Equatable {
    var game: Game?
    var loaded: Bool
    var audio: Bool
    var rect: [Double]?        // left, top, width, height in fractions of the Mac's window, when small games float on the big one
}

/// CSS grid tracks and slots from Clutch, e.g. cols "3fr 1fr", slot ["1", "1 / span 3"]
struct GridSpec: Decodable, Equatable {
    var cols: String
    var rows: String
    var slots: [[String]]

    var columnFractions: [Double] { Self.tracks(cols) }
    var rowFractions: [Double] { Self.tracks(rows) }

    /// "2fr 1fr" -> [2, 1]; "repeat(4, 1fr)" -> [1, 1, 1, 1]
    static func tracks(_ css: String) -> [Double] {
        let s = css.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("repeat(") {
            let inner = s.dropFirst(7).dropLast()
            let parts = inner.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            let n = Int(parts.first ?? "1") ?? 1
            let each = fr(parts.count > 1 ? parts[1] : "1fr")
            return Array(repeating: each, count: max(1, n))
        }
        let list = s.split(separator: " ").map { fr(String($0)) }
        return list.isEmpty ? [1] : list
    }
    private static func fr(_ t: String) -> Double { Double(t.replacingOccurrences(of: "fr", with: "")) ?? 1 }

    /// "1 / span 3" -> (start: 0, span: 3), zero-based; "2" -> (1, 1)
    static func line(_ css: String) -> (start: Int, span: Int) {
        let parts = css.split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) }
        let start = max(0, (Int(parts.first ?? "1") ?? 1) - 1)
        var span = 1
        if parts.count > 1, parts[1].hasPrefix("span") {
            span = Int(parts[1].dropFirst(4).trimmingCharacters(in: .whitespaces)) ?? 1
        }
        return (start, max(1, span))
    }
}

/// A command for Clutch, the same set its own controls have
enum Command: Encodable {
    case open(String), listen(String), close(String), view(String), layout(String), muteAll, unmute
    case volume(Int)           // 0 to 100
    case window(Bool)          // open (true) or close (false) Clutch's window on the Mac

    private enum K: String, CodingKey { case action, espnId, view, layout, open, value }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: K.self)
        switch self {
        case .open(let id): try c.encode("open", forKey: .action); try c.encode(id, forKey: .espnId)
        case .listen(let id): try c.encode("listen", forKey: .action); try c.encode(id, forKey: .espnId)
        case .close(let id): try c.encode("close", forKey: .action); try c.encode(id, forKey: .espnId)
        case .view(let v): try c.encode("view", forKey: .action); try c.encode(v, forKey: .view)
        case .layout(let l): try c.encode("layout", forKey: .action); try c.encode(l, forKey: .layout)
        case .muteAll: try c.encode("muteAll", forKey: .action)
        case .unmute: try c.encode("unmute", forKey: .action)
        case .volume(let v): try c.encode("volume", forKey: .action); try c.encode(v, forKey: .value)
        case .window(let open): try c.encode("window", forKey: .action); try c.encode(open, forKey: .open)
        }
    }
}
