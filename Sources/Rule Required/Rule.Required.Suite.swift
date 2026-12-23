#if Command
    internal import Rule

    extension Rule.Required {
        package struct Suite: Hashable, Sendable {
            package let constraints: [Swift.String]

            package init?(demangled text: Swift.String) {
                var depth = 0
                var opened: [Swift.String.Index] = []
                var generics: Swift.Range<Swift.String.Index>?
                var parameters: Swift.String.Index?
                var closed: Swift.String.Index?
                var previous: Swift.Character?
                for index in text.indices {
                    let character = text[index]
                    defer { previous = character }
                    switch character {
                    case "(" where depth == 0 && !text[index...].hasPrefix("(extension in "):
                        if parameters == nil {
                            parameters = index
                            if let closed, text.index(after: closed) == index, let open = opened.last { generics = open..<closed }
                        }
                        depth += 1

                    case "<" where depth == 0:
                        opened.append(index)
                        depth += 1

                    case "<", "(", "[": depth += 1

                    case ">" where previous != "-":
                        depth -= 1
                        if depth == 0 { closed = index }

                    case ")", "]": depth -= 1
                    default: break
                    }
                }
                guard let generics, let clause = text[generics].firstRange(of: " where "), let arrow = Self.arrow(in: text) else { return nil }
                let result = text[arrow...].drop { $0 == " " }
                guard result == "Swift.Bool" || result == "Swift.String?" || result.hasPrefix("[") || result.hasSuffix("Conformance.Violation?") else { return nil }
                var found: [Swift.String] = []
                for constraint in Self.split(text[clause.upperBound..<generics.upperBound]) {
                    guard let colon = constraint.firstRange(of: ": ") else { continue }
                    let subject = constraint[..<colon.lowerBound]
                    let named = constraint[colon.upperBound...]
                    guard subject.allSatisfy(\.isLetter), !named.contains("~") else { continue }
                    found.append(Swift.String(named))
                }
                if found.count > 1 { found.removeAll { $0 == "Swift.Equatable" } }
                guard !found.isEmpty else { return nil }
                constraints = found
            }
        }
    }

    extension Rule.Required.Suite {
        static func arrow(in text: Swift.String) -> Swift.String.Index? {
            var depth = 0
            var previous: Swift.Character?
            var found: Swift.String.Index?
            for index in text.indices {
                let character = text[index]
                if character == ">", previous == "-" {
                    if depth == 0 { found = text.index(after: index) }
                } else if "<([".contains(character) {
                    depth += 1
                } else if ">)]".contains(character) {
                    depth -= 1
                }
                previous = character
            }
            return found
        }

        static func split(_ text: Swift.Substring) -> [Swift.Substring] {
            var depth = 0
            var parts: [Swift.Substring] = []
            var start = text.startIndex
            for index in text.indices {
                let character = text[index]
                if "<([".contains(character) { depth += 1 }
                if ">)]".contains(character) { depth -= 1 }
                guard character == ",", depth == 0 else { continue }
                parts.append(text[start..<index])
                start = text.index(index, offsetBy: 2, limitedBy: text.endIndex) ?? text.endIndex
            }
            parts.append(text[start...])
            return parts
        }

        package static func isCandidate(_ identifier: Swift.String) -> Swift.Bool {
            identifier.hasPrefix("s:") && !["s:7Testing", "s:s", "s:S"].contains(where: identifier.hasPrefix)
        }
    }
#endif
