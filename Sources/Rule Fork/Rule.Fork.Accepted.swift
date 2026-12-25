#if Command
    package import Rule

    extension Rule.Fork {
        package struct Accepted: Swift.Sendable, Swift.Hashable {
            package var differences: [Difference]

            package init(differences: [Difference] = []) {
                self.differences = differences
            }
        }
    }

    extension Rule.Fork.Accepted {
        package static let heading = "## What differs from "

        package init(readme: Swift.String) {
            var differences: [Rule.Fork.Difference] = []
            var inside = false
            var fenced = false
            var item: (line: Swift.Int, text: Swift.String)?
            func end() {
                if let item { differences.append(Rule.Fork.Difference(item: item.text, line: item.line)) }
                item = nil
            }
            for (index, raw) in readme.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                let line = Swift.String(raw.hasSuffix("\r") ? raw.dropLast() : raw)
                let opens = line.hasPrefix("```")
                let code = fenced || opens
                if opens { fenced.toggle() }
                if !code, line.hasPrefix("#") {
                    end()
                    let level = line.prefix { $0 == "#" }.count
                    if level <= 2 { inside = line.hasPrefix(Self.heading) }
                    continue
                }
                guard inside else { continue }
                let trimmed = line.trimmingPrefix(while: \.isWhitespace)
                if trimmed.isEmpty {
                    if !code { end() }
                } else if (!code && (line.hasPrefix("- ") || line.hasPrefix("* "))) || item == nil {
                    end()
                    item = (index + 1, line)
                } else if var current = item {
                    current.text += " \(trimmed)"
                    item = current
                }
            }
            end()
            self.init(differences: differences)
        }

        package var unchecked: [Rule.Fork.Difference] {
            differences.filter { $0.kind == nil }
        }

        package var fallbacks: [Rule.Fork.Difference] {
            differences.filter { $0.kind == .fallback }
        }

        package func review(
            _ gaps: [Rule.Fork.Oracle.Gap],
            on platform: Rule.Fork.Difference.Platform = .current
        ) -> Rule.Fork.Review<Rule.Fork.Oracle.Gap> {
            Rule.Fork.Review(
                gaps: gaps,
                differences: differences.filter { $0.kind?.oracle == true && $0.holds(on: platform) },
                kind: { Rule.Fork.Difference.Kind($0.kind) },
                subjects: Rule.Fork.Difference.subjects
            )
        }

        package func review(
            _ gaps: [Rule.Fork.Input.Gap],
            on platform: Rule.Fork.Difference.Platform = .current
        ) -> Rule.Fork.Review<Rule.Fork.Input.Gap> {
            Rule.Fork.Review(
                gaps: gaps,
                differences: differences.filter { $0.kind == .input && $0.holds(on: platform) },
                kind: { _ in .input },
                subjects: { $0.cause.isEmpty ? [] : [$0.cause] }
            )
        }

        package func review(
            _ gaps: [Rule.Fork.Surface.Gap],
            on platform: Rule.Fork.Difference.Platform = .current
        ) -> Rule.Fork.Review<Rule.Fork.Surface.Gap> {
            Rule.Fork.Review(
                gaps: gaps,
                differences: differences.filter { $0.kind?.surface == true && $0.holds(on: platform) },
                kind: { Rule.Fork.Difference.Kind($0.kind) },
                subjects: Rule.Fork.Difference.subjects
            )
        }
    }
#endif
