#if Command
    package import Git
    internal import Rule

    extension Rule.Source.Surface {
        package struct Kept: Swift.Sendable, Swift.Hashable {
            package var parts: [Swift.String: Swift.String]

            package init(parts: [Swift.String: Swift.String] = [:]) {
                self.parts = parts
            }
        }
    }

    extension Rule.Source.Surface.Kept {
        package static let heading = "## What is kept from "

        package init(readme: Swift.String) {
            var parts: [Swift.String: Swift.String] = [:]
            var inside = false
            var fenced = false
            for line in readme.split(whereSeparator: \.isNewline) {
                if line.hasPrefix("```") { fenced.toggle() }
                guard !fenced else { continue }
                if line.hasPrefix("# ") || line.hasPrefix("## ") { inside = line.hasPrefix(Self.heading) }
                guard inside, line.hasPrefix("- `") || line.hasPrefix("* `") else { continue }
                let pieces = line.dropFirst(3).split(separator: "`", maxSplits: 1, omittingEmptySubsequences: false)
                guard pieces.count == 2, pieces[1].hasPrefix(":") else { continue }
                let reason = pieces[1].dropFirst().trimmingPrefix(while: \.isWhitespace)
                var path = pieces[0]
                while path.last == "/" { path.removeLast() }
                if !path.isEmpty, !reason.isEmpty { parts[Swift.String(path)] = Swift.String(reason) }
            }
            self.init(parts: parts)
        }

        package func holds(_ path: Git.Path) -> Swift.Bool {
            parts.keys.contains { path.description == $0 || path.description.hasPrefix($0 + "/") }
        }

        package func files(
            of upstream: [(path: Swift.String, text: Swift.String)],
            same text: (Swift.String) -> Swift.String?
        ) -> Swift.Set<Swift.String> {
            guard !parts.isEmpty else { return [] }
            return Swift.Set(upstream.filter { Git.Path(rawValue: $0.path).map(holds) == true && text($0.path).map { Swift.Array($0.utf8) } == Swift.Array($0.text.utf8) }.map(\.path))
        }
    }
#endif
