#if Command
    import File_System
    import Lint
    import Lint_Place
    import Rule
    import Source_Linter
    import Source_Measurement
    import Testing

    @Test
    func `a manifest the rule cannot read is an error finding of that rule, not an unmeasured report`() throws {
        let file = File.Path("/package/Package.swift")
        let rule = Lint.Rule.ID("bare string dependency")
        let outcome = Lint.Run.Outcome(
            files: [file],
            rules: [rule],
            observations: [
                .init(
                    file: file,
                    rule: rule,
                    coverage: .unmeasured(.unsupportedSourceShape("expected exactly one Package initializer; found 0")),
                    applicability: .applicable
                )
            ]
        )
        let read = Rule.Source.Measurement.unreadable(outcome)
        #expect(read.observations.map(\.coverage) == [.measured])
        #expect(read.findings.count == 1)
        let finding = try #require(read.findings.first)
        #expect(finding.record.severity == .error)
        #expect(finding.record.identifier == "bare string dependency")
        #expect(finding.record.message.contains("expected exactly one Package initializer; found 0"))
        #expect(read.repairs.map(\.rule) == [rule])
    }

    @Test
    func `a file without semantic context stays unmeasured`() {
        let file = File.Path("/package/Sources/A/A.swift")
        let rule = Lint.Rule.ID("raw concept")
        let outcome = Lint.Run.Outcome(
            files: [file],
            rules: [rule],
            observations: [
                .init(file: file, rule: rule, coverage: .unmeasured(.missingSemanticContext), applicability: .applicable)
            ]
        )
        let read = Rule.Source.Measurement.unreadable(outcome)
        #expect(read == outcome)
    }
#endif
