import Foundation

/// Reads game stats exported from a game tracking app.
///
/// Export formats vary, so this accepts the two common shapes and treats
/// every numeric column it doesn't recognise as a stat (name = column header). That means new
/// metrics flow in with no code change. Recognised columns (case-insensitive, any of):
///   date | game date        opponent | vs | team        result | score
///   minutes | minutes played | min                     player | name
///   competition | event | tournament
/// A "Category: Stat" header (e.g. "Goalkeeping: Saves") sets the stat's category.
///
///  - CSV: one row per game (or per player per game).
///  - JSON: an array of flat objects with the same keys, or `{ "games": [ ... ] }`.
public enum GameStatsImport {

    public struct ParsedGame: Equatable, Sendable {
        public var date: Date
        public var opponent: String
        public var competition: String
        public var result: String
        public var minutes: Double?
        public var player: String?
        public var stats: [(name: String, category: String, value: Double)]

        public static func == (a: ParsedGame, b: ParsedGame) -> Bool {
            a.date == b.date && a.opponent == b.opponent && a.player == b.player &&
            a.stats.map(\.name) == b.stats.map(\.name) && a.stats.map(\.value) == b.stats.map(\.value)
        }
    }

    public enum ImportError: Error { case empty, noDateColumn, unreadable }

    static let dateKeys = ["date", "game date", "gamedate", "match date"]
    static let opponentKeys = ["opponent", "vs", "versus", "team", "opposition"]
    static let resultKeys = ["result", "score", "final"]
    static let minuteKeys = ["minutes", "minutes played", "min", "mins"]
    static let playerKeys = ["player", "name", "player name"]
    static let compKeys = ["competition", "event", "tournament", "league"]

    public static func parse(data: Data, filename: String) throws -> [ParsedGame] {
        if filename.lowercased().hasSuffix(".json") { return try parseJSON(data) }
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
        else { throw ImportError.unreadable }
        return try parseCSV(text)
    }

    public static func parseCSV(_ text: String) throws -> [ParsedGame] {
        let rows = csvRows(text).filter { !$0.allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty } }
        guard let header = rows.first, rows.count > 1 else { throw ImportError.empty }
        let objects: [[String: String]] = rows.dropFirst().map { r in
            Dictionary(zip(header, r).map { ($0.trimmingCharacters(in: .whitespaces), $1) }, uniquingKeysWith: { a, _ in a })
        }
        return try objects.compactMap(game(from:))
    }

    public static func parseJSON(_ data: Data) throws -> [ParsedGame] {
        let any = try JSONSerialization.jsonObject(with: data)
        let list: [[String: Any]]
        if let a = any as? [[String: Any]] { list = a }
        else if let o = any as? [String: Any], let a = o["games"] as? [[String: Any]] { list = a }
        else { throw ImportError.unreadable }
        guard !list.isEmpty else { throw ImportError.empty }
        return try list.compactMap { obj in
            try game(from: obj.mapValues { v in
                if let n = v as? NSNumber { return n.stringValue }
                return "\(v)"
            })
        }
    }

    static func game(from row: [String: String]) throws -> ParsedGame? {
        func find(_ keys: [String]) -> (String, String)? {
            row.first { keys.contains($0.key.lowercased()) }.map { ($0.key, $0.value) }
        }
        guard let (dk, dv) = find(dateKeys) else { throw ImportError.noDateColumn }
        guard let date = parseDate(dv) else { return nil }
        var used: Set<String> = [dk]
        func take(_ keys: [String]) -> String? {
            guard let (k, v) = find(keys) else { return nil }
            used.insert(k); return v.trimmingCharacters(in: .whitespaces)
        }
        let opp = take(opponentKeys) ?? ""
        let res = take(resultKeys) ?? ""
        let mins = take(minuteKeys).flatMap(Double.init)
        let player = take(playerKeys)
        let comp = take(compKeys) ?? ""
        var stats: [(String, String, Double)] = []
        for (k, v) in row.sorted(by: { $0.key < $1.key }) where !used.contains(k) {
            guard let n = Double(v.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "%", with: "")) else { continue }
            let parts = k.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            stats.append(parts.count == 2 ? (parts[1], parts[0], n) : (k, "", n))
        }
        return ParsedGame(date: date, opponent: opp, competition: comp, result: res,
                          minutes: mins, player: player?.isEmpty == true ? nil : player,
                          stats: stats.map { (name: $0.0, category: $0.1, value: $0.2) })
    }

    static func parseDate(_ s: String) -> Date? {
        let t = s.trimmingCharacters(in: .whitespaces)
        if let d = ISO8601DateFormatter().date(from: t) { return d }
        for fmt in ["yyyy-MM-dd", "MM/dd/yyyy", "M/d/yyyy", "M/d/yy", "yyyy-MM-dd HH:mm", "MM-dd-yyyy"] {
            let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = fmt
            if let d = f.date(from: t) { return d }
        }
        return nil
    }

    /// RFC-4180-ish CSV splitter (quoted fields, escaped quotes, CRLF).
    static func csvRows(_ text: String) -> [[String]] {
        var rows: [[String]] = [], row: [String] = [], field = ""
        var inQuotes = false
        var it = Array(text).makeIterator()
        var pending: Character? = nil
        while let c = pending ?? it.next() {
            pending = nil
            if inQuotes {
                if c == "\"" {
                    if let n = it.next() { if n == "\"" { field.append("\"") } else { inQuotes = false; pending = n } }
                    else { inQuotes = false }
                } else { field.append(c) }
            } else {
                switch c {
                case "\"": inQuotes = true
                case ",": row.append(field); field = ""
                case "\n", "\r\n": row.append(field); rows.append(row); row = []; field = ""
                case "\r": break
                default: field.append(c)
                }
            }
        }
        if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
        return rows
    }
}
