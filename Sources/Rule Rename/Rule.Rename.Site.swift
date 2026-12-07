public import Rule_Model
import Standard_Library_Extensions

extension Rule.Rename {
    /// One use of an old name, as a compiler's warning places it: the file, the line and the column (both from 1,
    /// the column in UTF-8 bytes), the old name and the new one as `renamed:` spells them. A site that is a
    /// ``rewrite`` holds in `new` the text that replaces the whole use, with `$0`, `$1` … for the arguments the
    /// use is written with.
    public struct Site: Sendable, Hashable {
        public let path: Swift.String
        public let line: Swift.Int
        public let column: Swift.Int
        public let old: Swift.String
        public let new: Swift.String
        public let rewrite: Swift.Bool

        public init(
            path: Swift.String,
            line: Swift.Int,
            column: Swift.Int,
            old: Swift.String,
            new: Swift.String,
            rewrite: Swift.Bool = false
        ) {
            self.rewrite = rewrite
            self.path = path
            self.line = line
            self.column = column
            self.old = old
            self.new = new
        }
    }
}

extension Rule.Rename.Site {
    /// The sites a build's output names, each once, in the order they first appear.
    ///
    /// A line counts when it is `<path>:<line>:<column>: warning: '<old>' is deprecated: renamed to '<new>'`
    /// (a forwarder marked `deprecated, renamed:`), `... error: '<old>' has been renamed to '<new>'` (one marked
    /// `unavailable`), or `... warning: '<old>' is deprecated: rewrite: <text>` (one marked
    /// `deprecated, message: "rewrite: <text>"`, for a use whose arguments change), with or without the
    /// terminal's colours and a diagnostic group after it. Each counts as a warning or as an error, and with
    /// "replaced by" in place of "renamed to".
    public static func all(in output: Swift.String) -> [Self] {
        var seen: Swift.Set<Self> = []
        var sites: [Self] = []
        for line in output.split(separator: "\n", omittingEmptySubsequences: true) {
            guard let site = Self(line: Self.plain(Swift.String(line))), seen.insert(site).inserted else { continue }
            sites.append(site)
        }
        return sites
    }

    /// A build that treats warnings as errors reports a deprecated use as an error, and the compiler says
    /// "replaced by" where the new name is a path (`push.back(_:)`).
    private static let severities = [": warning: '", ": error: '"]

    private static let phrases = [
        "' is deprecated: renamed to '",
        "' is deprecated: replaced by '",
        "' has been renamed to '",
        "' has been replaced by '",
    ]

    private static let markers: [(Swift.String, Swift.String)] = severities.flatMap { severity in
        phrases.map { (severity, $0) }
    }

    private init?(line: Swift.String) {
        for (severity, renamed) in Self.markers {
            guard let head = line.range(of: severity) else { continue }
            let rest = line[head.upperBound...]
            guard let middle = rest.range(of: renamed) else { continue }
            let old = Swift.String(rest[..<middle.lowerBound])
            let tail = rest[middle.upperBound...]
            guard let close = tail.firstIndex(of: "'") else { continue }
            let new = Swift.String(tail[..<close])
            guard !new.isEmpty else { continue }
            let place = line[..<head.lowerBound].split(separator: ":", omittingEmptySubsequences: false)
            guard place.count >= 3,
                let column = place.last.flatMap({ Swift.Int($0) }),
                let number = place.dropLast().last.flatMap({ Swift.Int($0) })
            else { continue }
            let path = place[..<(place.count - 2)].joined(separator: ":")
            self.init(path: path, line: number, column: column, old: old, new: new)
            return
        }
        let marker = "' is deprecated: rewrite: "
        guard let head = Self.severities.lazy.compactMap({ line.range(of: $0) }).first,
            let middle = line[head.upperBound...].range(of: marker)
        else { return nil }
        let old = Swift.String(line[head.upperBound..<middle.lowerBound])
        var text = line[middle.upperBound...]
        if let group = text.range(of: " [#") { text = text[..<group.lowerBound] }
        let place = line[..<head.lowerBound].split(separator: ":", omittingEmptySubsequences: false)
        guard place.count >= 3, !text.isEmpty,
            let column = place.last.flatMap({ Swift.Int($0) }),
            let number = place.dropLast().last.flatMap({ Swift.Int($0) })
        else { return nil }
        let path = place[..<(place.count - 2)].joined(separator: ":")
        self.init(path: path, line: number, column: column, old: old, new: Swift.String(text), rewrite: true)
    }

    /// The line without the terminal's colour sequences (`ESC [ … m`).
    private static func plain(_ line: Swift.String) -> Swift.String {
        guard line.contains("\u{1B}") else { return line }
        var result = ""
        var escaped = false
        for character in line {
            if escaped {
                if character == "m" { escaped = false }
                continue
            }
            if character == "\u{1B}" {
                escaped = true
                continue
            }
            result.append(character)
        }
        return result
    }
}
