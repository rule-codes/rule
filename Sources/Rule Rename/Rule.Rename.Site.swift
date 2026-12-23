#if Command
    package import Cardinal
    package import File_System
    package import Rule
    import Standard_Library_Extensions
    package import Text

    extension Rule.Rename {
        package struct Site: Sendable, Hashable {
            package let path: File.Path
            package let line: Text.Line.Number
            package let column: Text.Line.Column
            package let old: Swift.String
            package let new: Swift.String
            package let rewrite: Swift.Bool

            package init(
                path: File.Path,
                line: Text.Line.Number,
                column: Text.Line.Column,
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
        package static func all(in output: Swift.String) -> [Rule.Rename.Site] {
            var seen: Swift.Set<Self> = []
            var sites: [Self] = []
            for line in output.split(separator: "\n", omittingEmptySubsequences: true) {
                guard let site = Self(line: Self.plain(Swift.String(line))), seen.insert(site).inserted else { continue }
                sites.append(site)
            }
            return sites
        }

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
                guard place.count >= 3, let (path, number, column) = Self.place(place) else { continue }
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
            guard place.count >= 3, !text.isEmpty, let (path, number, column) = Self.place(place) else { return nil }
            self.init(path: path, line: number, column: column, old: old, new: Swift.String(text), rewrite: true)
        }

        private static func place(
            _ place: [Swift.Substring]
        ) -> (File.Path, Text.Line.Number, Text.Line.Column)? {
            guard let column = place.last.flatMap({ Swift.UInt($0) }),
                let number = place.dropLast().last.flatMap({ Swift.UInt($0) })
            else { return nil }
            let path: File.Path
            do throws(File.Path.Error) {
                path = try File.Path(place[..<(place.count - 2)].joined(separator: ":"))
            } catch {
                return nil
            }
            return (path, Text.Line.Number(number), Text.Line.Column(_unchecked: Cardinal(column)))
        }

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
#endif
