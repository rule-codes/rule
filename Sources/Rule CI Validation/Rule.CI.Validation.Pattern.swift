import Rule_CI_Model
import Rule_Model

import struct Swift.String

extension Rule.CI.Validation {
    /// The regular expressions the README rules are written in, and the
    /// one place they are compiled.
    ///
    /// They are kept as patterns rather than rewritten as hand-parsed
    /// predicates on purpose. Each one is a *published* control whose
    /// exact reach people reason about when they decide whether a
    /// mention is sanctioned or a citation is internal; transcribing
    /// them into bespoke scanning code would change the reach in ways no
    /// reviewer could see. Their retired spellings are reproduced
    /// verbatim, and the differential gate is what proves the engines
    /// agree.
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

        /// The compiled pattern. A `Regex` is not `Sendable`, so the pattern
        /// keeps its text and compiles it where it is matched.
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

        /// One match: the whole match, its capture groups, and where it
        /// starts.
        struct Match {
            let range: Range<String.Index>
            let groups: [String?]

            var whole: String { groups[0] ?? "" }
        }

        func firstMatch(in text: String) -> Match? {
            matches(in: text).first
        }

        /// Every non-overlapping match, left to right — `finditer`.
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
