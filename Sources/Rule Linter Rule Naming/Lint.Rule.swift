#if Command
    public import Lint
    public import Lint_Place
    internal import SwiftSyntax

    extension Lint.Rule {
        public var `sparing C mirrors`: Lint.Rule {
            sparing { source in Naming.Mirror.spans(in: source.tree, converter: source.converter) }
        }

        public var `sparing C arguments`: Lint.Rule {
            sparing { source in Naming.Boundary.spans(in: source.tree, converter: source.converter) }
        }

        public var `sparing witnesses`: Lint.Rule {
            sparing { source in Naming.Witness.spans(in: source) }
        }

        public var `skipping deprecated`: Lint.Rule {
            sparing { source in Naming.Deprecated.spans(in: source.tree, converter: source.converter) }
        }

        internal func sparing(
            _ spans: @escaping @Sendable (borrowing Lint.Source.Parsed) -> [(start: SourceLocation, end: SourceLocation)]
        ) -> Lint.Rule {
            Lint.Rule(
                id: id,
                default: severity.default,
                suppression: suppression,
                definition: definition,
                controls: controls,
                observe: { (source: borrowing Lint.Source.Parsed, severity) in
                    let observation = self.observe(source, severity)
                    guard !observation.findings.isEmpty else { return observation }
                    let found = spans(source)
                    guard !found.isEmpty else { return observation }
                    let file = source.file
                    let bounds = Self.merged(
                        found.map { span in
                            (
                                Source.Location.init(fileID: file.name.id, line: Text.Line.Number(UInt(span.start.line)), column: Text.Line.Column(_unchecked: Cardinal(UInt(span.start.column))))
                                    .position,
                                Source.Location.init(fileID: file.name.id, line: Text.Line.Number(UInt(span.end.line)), column: Text.Line.Column(_unchecked: Cardinal(UInt(span.end.column)))).position
                            )
                        }
                    )
                    let kept = observation.findings.filter { !Self.spared($0.location.position, by: bounds) }
                    return Lint.Rule.Observation(
                        findings: kept,
                        coverage: observation.coverage,
                        applicability: observation.applicability
                    )
                },
                repair: repair
            )
        }

        private static func merged<Position: Swift::Comparable>(_ spans: [(Position, Position)]) -> [(Position, Position)] {
            var result: [(Position, Position)] = []
            for span in spans.sorted(by: { $0.0 < $1.0 }) {
                if let index = result.indices.last, span.0 <= result[index].1 {
                    result[index].1 = Swift::max(result[index].1, span.1)
                } else {
                    result.append(span)
                }
            }
            return result
        }

        private static func spared<Position: Swift::Comparable>(_ position: Position, by spans: [(Position, Position)]) -> Swift::Bool {
            var low = 0
            var high = spans.count
            while low < high {
                let middle = (low + high) / 2
                if spans[middle].0 <= position { low = middle + 1 } else { high = middle }
            }
            return low > 0 && position < spans[low - 1].1
        }
    }
#endif
