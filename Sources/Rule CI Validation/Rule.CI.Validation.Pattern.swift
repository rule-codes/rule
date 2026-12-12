import Rule

import struct Swift.String

extension Rule.CI.Validation {
    struct Pattern: Sendable {
        private let pattern: String
        private let anchorsMatchLines: Bool
        private let dotMatchesNewlines: Bool

        init(_ pattern: String, anchorsMatchLines: Bool = false, dotMatchesNewlines: Bool = false) {
            self.pattern = pattern
            self.anchorsMatchLines = anchorsMatchLines
            self.dotMatchesNewlines = dotMatchesNewlines
            _ = expression
        }

        private var expression: Regex<AnyRegexOutput> {
            do {
                var expression = try Regex(pattern)
                if anchorsMatchLines {
                    expression = expression.anchorsMatchLineEndings()
                }
                if dotMatchesNewlines {
                    expression = expression.dotMatchesNewlines()
                }
                return expression
            } catch {
                preconditionFailure("literal pattern does not compile: \(pattern)")
            }
        }

        struct Match {
            let range: Range<String.Index>
            let groups: [String?]

            var whole: String { groups[0] ?? "" }
        }

        func firstMatch(in text: String) -> Match? {
            matches(in: text).first
        }

        func matches(in text: String) -> [Match] {
            text.matches(of: expression).map { result in
                let groups = result.output.map { element in
                    element.substring.map(String.init)
                }
                return Match(range: result.range, groups: groups)
            }
        }
    }
}
