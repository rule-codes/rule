import Lint
import Linter_Rules_Test_Support

extension Lint.Rule {
    /// The findings of this rule on `source` at `path`.
    func findings(_ source: Swift::String, at path: Swift::String) -> [Diagnostic.Record] {
        observe(Lint.Source.parsed(from: source, file: path), .warning).findings
    }

    /// The observation of this rule on `source` at `path`.
    func observation(_ source: Swift::String, at path: Swift::String) -> Lint.Rule.Observation {
        observe(Lint.Source.parsed(from: source, file: path), .warning)
    }
}
