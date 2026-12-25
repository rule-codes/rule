#if Command
    import Product_Macro
    package import Path
    package import Rule

    extension Rule.Conformance {
        @Memberwise
        package struct Diagnostic: Sendable, Hashable {
            package let file: Path::Path
            package let line: Swift.Int
            package let error: Swift.Bool
            package let message: Swift.String
        }
    }

    extension Rule.Conformance.Diagnostic {
        package static func all(in output: Swift.String) -> [Self] {
            var seen: Swift.Set<Self> = []
            var found: [Self] = []
            for line in plain(output).split(separator: "\n") {
                for (marker, error) in [(": error: ", true), (": warning: ", false)] {
                    guard let range = line.firstRange(of: marker) else { continue }
                    let place = line[..<range.lowerBound].split(separator: ":", omittingEmptySubsequences: false)
                    guard place.count >= 3, let number = Swift.Int(place[place.endIndex - 2]), let column = place.last, Swift.Int(column) != nil else { continue }
                    let file = place.dropLast(2).joined(separator: ":").trimmingPrefix(while: \.isWhitespace)
                    guard let path = Path::Path(checking: Swift.String(file)) else { continue }
                    let diagnostic = Self(file: path, line: number, error: error, message: Swift.String(line[range.upperBound...]))
                    if seen.insert(diagnostic).inserted { found.append(diagnostic) }
                }
            }
            return found
        }

        static func plain(_ text: Swift.String) -> Swift.String {
            guard text.contains("\u{1B}") else { return text }
            var result = ""
            var escaping = false
            for character in text {
                if escaping {
                    if character.isLetter { escaping = false }
                    continue
                }
                if character == "\u{1B}" {
                    escaping = true
                    continue
                }
                result.append(character)
            }
            return result
        }

        package func refuses(_ conformance: Rule.Conformance.Name) -> Swift.Bool {
            message.contains("conform to the '\(conformance.spelled)' protocol") || message.contains("conform to '\(conformance.spelled)'")
                || message.contains("conform to protocol '\(conformance.spelled)'")
        }

        package var sendableSubject: Swift.String? {
            guard let range = message.firstRange(of: "'Sendable'-conforming ") else { return nil }
            let rest = message[range.upperBound...].drop { $0 != "'" }.dropFirst()
            guard let end = rest.firstIndex(of: "'") else { return nil }
            return Swift.String(rest[..<end])
        }
    }
#endif
