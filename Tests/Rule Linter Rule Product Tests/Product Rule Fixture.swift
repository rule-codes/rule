#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support

    extension Lint.Rule {
        func findings(_ source: Swift::String, at path: Swift::String) -> [Diagnostic.Record] {
            observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(path)), .warning).findings
        }

        func observation(_ source: Swift::String, at path: Swift::String) -> Lint.Rule.Observation {
            observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(path)), .warning)
        }
    }
#endif
