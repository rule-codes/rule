#if Command
    import File_System
    import Git
    import Lint
    import Lint_Place
    import Linter
    import Path
    import Rule
    import Rule_Source
    import Source_Linter
    import Source_Measurement
    import Testing

    private func bytes(_ text: Swift.String) -> [Swift.UInt8] { Swift.Array(text.utf8) }

    @Test
    func `a file whose leading comments carry the swift-format directive is generated`() {
        #expect(Rule.Source.Subject.isGenerated(bytes("// swift-format-ignore-file\nenum A {}\n")))
        #expect(Rule.Source.Subject.isGenerated(bytes("// swift-format-ignore-file\r\n// swiftlint:disable all\n\nimport B\n")))
        #expect(Rule.Source.Subject.isGenerated(bytes("// Generated.\n/* by a tool */\n\n// swift-format-ignore-file\nenum A {}\n")))
        #expect(Rule.Source.Subject.isGenerated(bytes("\u{FEFF}// swift-format-ignore-file\n")))
        #expect(Rule.Source.Subject.isGenerated(bytes("// swift-format-ignore-file")))
    }

    @Test
    func `a file without the directive before its first token is not generated`() {
        #expect(!Rule.Source.Subject.isGenerated(bytes("enum A {}\n// swift-format-ignore-file\n")))
        #expect(!Rule.Source.Subject.isGenerated(bytes("/// swift-format-ignore-file\nenum A {}\n")))
        #expect(!Rule.Source.Subject.isGenerated(bytes("// swift-format-ignore-file: reason\nenum A {}\n")))
        #expect(!Rule.Source.Subject.isGenerated(bytes("/* // swift-format-ignore-file */\nenum A {}\n")))
        #expect(!Rule.Source.Subject.isGenerated(bytes("")))
    }

    private func subject(_ paths: [Git.Path], root: Swift.String = "/repo") -> Rule.Source.Subject {
        .init(
            identity: "rule-codes/example@0123456789abcdef0123456789abcdef01234567",
            root: root,
            artifacts: paths.map {
                .init(path: $0, kind: .swift, purpose: .governedSource, provenance: .authored, digest: .init("00"))
            }
        )
    }

    @Test
    func `the linted paths leave out generated files and the directories swift-linter does not walk`() {
        let subject = subject([
            "Package.swift",
            "Sources/A/A.swift",
            "Sources/A/A.kernels.swift",
            "Sources/A/A.docc/Snippet.swift",
            "Benchmarks/.benchmarks/Run.swift",
            "Sources/A/DerivedData.swift",
        ])
        #expect(
            subject.linted(generated: ["Sources/A/A.kernels.swift"]) == [
                "Package.swift",
                "Sources/A/A.swift",
                "Sources/A/DerivedData.swift",
            ]
        )
    }

    private func outcome(files: [Swift.String], rule: Swift.String) throws(File.Path.Error) -> Lint.Run.Outcome {
        let ruleID = Lint.Rule.ID(rule)
        let paths = try files.map { file throws(File.Path.Error) in try File.Path(file) }
        let observations: [Lint.Run.Observation] = paths.map {
            .init(
                file: $0,
                rule: ruleID,
                coverage: .measured,
                applicability: .applicable
            )
        }
        return Lint.Run.Outcome(
            files: paths,
            rules: [ruleID],
            observations: observations,
            controls: [
                .init(
                    identity: .init("control"),
                    rule: ruleID,
                    expectation: .clean,
                    actualFindings: 0,
                    coverage: .measured
                )
            ]
        )
    }

    @Test
    func `a generated file the linter did not read is not a file mismatch`() throws {
        let engine = Rule.Source.Engine.ID("swift-linter")
        let rule = Rule.Source.Check.ID(engine: engine, token: "comment in source")
        let subject = subject(["Package.swift", "Sources/A/A.swift", "Sources/A/Policy.swift"])
        let result = try outcome(files: ["/repo/Package.swift", "/repo/Sources/A/A.swift"], rule: rule.token)

        let measured = Rule.Source.Measurement.linter(
            engine: engine,
            subject: subject,
            rules: [rule],
            generated: ["Sources/A/Policy.swift"],
            outcome: result
        )
        #expect(measured.files == ["/repo/Package.swift", "/repo/Sources/A/A.swift"])
        guard case .clean = measured.verdict else {
            Issue.record("expected a clean measurement, got \(measured.verdict)")
            return
        }

        let mismatched = Rule.Source.Measurement.linter(
            engine: engine,
            subject: subject,
            rules: [rule],
            outcome: result
        )
        guard case .unmeasured(let reasons) = mismatched.verdict else {
            Issue.record("a file the linter skipped without cause must stay a mismatch")
            return
        }
        #expect(reasons.map(\.code) == ["file-mismatch"])
    }

    @Test
    func `the generated files of a subject are read from its checkout`() throws {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        defer { try? Fixture.remove(root) }
        let files = [
            "Package.swift": "// swift-tools-version: 6.4\nimport PackageDescription\n",
            "Sources/A/A.swift": "enum A {}\n",
            "Sources/A/Policy.swift": "// swift-format-ignore-file\n// swiftlint:disable all\n\nenum Policy {}\n",
        ]
        for (path, contents) in files {
            let file = Fixture.join(root, path)
            try Fixture.createDirectory(Swift.String(file[..<file.lastIndex(of: "/")!]))
            try Fixture.write(bytes: Swift.Array(contents.utf8), to: file)
        }
        let generated = Rule.Source.Application.generated(in: subject(files.keys.sorted().compactMap(Git.Path.init(rawValue:)), root: root))
        #expect(generated == ["Sources/A/Policy.swift"])
    }
#endif
