#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `ambient input in tests` = Lint.Rule(
            .`ambient input in tests`,
            default: .note,
            observe: { source, _ in
                Lint.Rule.ambientInputs(ofTest: source)
                    ?? Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
        )

        internal static func ambientInputs(
            ofTest source: borrowing Lint.Source.Parsed
        ) -> Lint.Rule.Observation? {
            guard let test = Manifest.Test(source) else { return nil }
            guard !test.live else { return Lint.Rule.Observation(findings: [], coverage: .measured) }
            let found = ProductAmbientInputVisitor.found(in: source.tree) + ProductAmbientInputVisitor.read(in: source.tree)
            var records: [Diagnostic.Record] = []
            for input in found {
                records.append(
                    Lint.Scope.record(
                        at: input.position,
                        in: source,
                        severity: .note,
                        identifier: "ambient input",
                        message: Guidance.Rule<Lint.Place>.`ambient input in tests`.message(
                            here: "`\(input.text)` makes one; write a known value, a seeded generator or a test clock."
                        )
                    )
                )
            }
            return Lint.Rule.Observation(findings: records, coverage: .measured)
        }
    }
#endif
