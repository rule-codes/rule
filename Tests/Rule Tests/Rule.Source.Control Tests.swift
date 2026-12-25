#if Command
    import File_System
    import Git
    import Rule
    import Rule_Source_Policy
    import Rule_Source_Workspace
    import Source_Execution
    import Source_Measurement
    import Testing
    import Version

    private let compound: Git.Path =
        "Tests/Rule CI Validation Tests/Fixtures/test-009/fail/swift-compound-names/Tests/Foo Primitives Tests/FooBufferTests.swift"
    private let linter = Rule.Source.Engine.ID("swift-linter")
    private let suffix = Rule.Source.Check.ID(engine: linter, token: "test file suffix")

    private func fixtureRoot(_ paths: [Swift.String]) throws(Fixture.Fault) -> Swift.String {
        let root = Fixture.temporaryPath(Fixture.uniqueName())
        for path in ["Package.swift", "Sources/Owned.swift"] + paths {
            let file = Fixture.join(root, path)
            try Fixture.createDirectory(Swift.String(file[..<file.lastIndex(of: "/")!]))
            let contents = path == "Package.swift" ? "// swift-tools-version: 6.4\nimport PackageDescription\n" : "enum Fixture {}\n"
            try Fixture.write(bytes: Array(contents.utf8), to: file)
        }
        return root
    }

    private let format = Rule.Source.Check.ID(engine: .init("swift-format"), token: "format")
    private let doubleConsume = "Tests/Cursor Tests/Fixtures/Double Consume Output.swift"
    private let ownedReplay = "Tests/Cursor Tests/Fixtures/Valid Owned Replay.swift"
    private let cursorControls = [
        doubleConsume,
        "Tests/Cursor Tests/Fixtures/Escape Borrowed Output.swift",
        "Tests/Cursor Tests/Fixtures/Mutate Backing With Live Output.swift",
        "Tests/Cursor Tests/Fixtures/Mutate Cursor With Live Output.swift",
        "Tests/Cursor Tests/Fixtures/Valid Borrowed Replay.swift",
        ownedReplay,
    ]

    @Test
    func `declared negative controls leave governed source and become controls of their rule`() throws {
        let root = try fixtureRoot(cursorControls)
        defer { try? Fixture.remove(root) }
        let subject = try Rule.Source.Workspace.subject(
            identity: "rule-codes/cursor@0123456789abcdef0123456789abcdef01234567",
            root: File.Directory(try File.Path(root)),
            paths: ["Package.swift", "Sources/Owned.swift"] + cursorControls
        )

        #expect(subject.governed.paths(of: .swift) == ["Package.swift", "Sources/Owned.swift"])
        let controls = subject.artifacts.compactMap { artifact -> Rule.Source.Artifact.Purpose.Control? in
            guard case .control(let control) = artifact.purpose else { return nil }
            return control
        }
        #expect(controls.count == cursorControls.count)
        #expect(controls.allSatisfy { $0.predicate == format })
        #expect(
            controls.contains(
                .init(identity: "rule-codes/cursor:\(doubleConsume)", predicate: format, expectation: .findings(1))
            )
        )
        #expect(
            controls.contains(
                .init(identity: "rule-codes/cursor:\(ownedReplay)", predicate: format, expectation: .findings(2))
            )
        )
    }

    @Test
    func `a declared negative control that is no longer a source artifact is a configuration error`() throws {
        let root = try fixtureRoot([doubleConsume])
        defer { try? Fixture.remove(root) }
        #expect(throws: Rule.Error.self) {
            try Rule.Source.Workspace.subject(
                identity: "rule-codes/cursor",
                root: File.Directory(try File.Path(root)),
                paths: ["Package.swift", "Sources/Owned.swift", doubleConsume]
            )
        }
    }

    @Test
    func `every declared negative control names a repository of the present organization`() {
        let controls = Rule.Source.Policy.current.negativeControls
        #expect(!controls.isEmpty)
        #expect(controls.allSatisfy { "\($0.repository)".hasPrefix("rule-codes/") })
    }

    @Test
    func `a repository without declared negative controls keeps them as governed source`() throws {
        let root = try fixtureRoot([compound.description])
        defer { try? Fixture.remove(root) }
        let subject = try Rule.Source.Workspace.subject(
            identity: "rule-codes/example",
            root: File.Directory(try File.Path(root)),
            paths: ["Package.swift", "Sources/Owned.swift", compound.description]
        )
        #expect(subject.governed == subject)
    }

    private func driver(
        findingsPerFile: Swift.Int,
        measured: Measured
    ) -> Rule.Source.Engine.Driver {
        .init(
            id: linter,
            measure: { subject, engine in
                let files = subject.paths(of: .swift).map { subject.root + "/" + $0.description }
                await measured.append(files)
                let findings = files.filter { $0.contains("/Fixtures/") }.flatMap { file in
                    Array(
                        repeating: Rule.Source.Finding(
                            rule: suffix,
                            diagnostic: .init(
                                location: .init(fileID: file, filePath: "\(file)", line: 5, column: 1),
                                severity: .error,
                                identifier: "test file suffix",
                                message: "fixture"
                            ),
                            repair: .unavailable(.init(code: "fixture", detail: file))
                        ),
                        count: findingsPerFile
                    )
                }
                return .init(
                    engine: linter,
                    subject: subject,
                    rules: .init(active: engine.rules, applicable: []),
                    files: files,
                    verdict: findings.isEmpty ? .clean : .findings(findings)
                )
            },
            repair: { _, _ in .init(edits: [], refusals: []) }
        )
    }

    private actor Measured {
        var runs: [[Swift.String]] = []
        func append(_ files: [Swift.String]) { runs.append(files) }
    }

    private func measure(findingsPerFile: Swift.Int) async throws(Fixture.Fault) -> (Rule.Source.Measurement, [[Swift.String]]) {
        do {
            let artifact = { (path: Git.Path, purpose: Rule.Source.Artifact.Purpose) in
                Rule.Source.Artifact(path: path, kind: .swift, purpose: purpose, provenance: .authored, digest: .init("00"))
            }
            let control = Rule.Source.Artifact.Purpose.Control(identity: "fixture", predicate: suffix, expectation: .findings(1))
            let subject = Rule.Source.Subject(
                identity: "rule-codes/example",
                root: "/repo",
                artifacts: [artifact("Sources/Owned.swift", .governedSource), artifact(compound, .control(control))]
            )
            let measured = Measured()
            let execution = try Rule.Source.Execution(drivers: [driver(findingsPerFile: findingsPerFile, measured: measured)])
            let profile = Rule.Source.Profile(
                revision: "test",
                engines: [
                    .init(
                        id: linter,
                        executable: "/bin/false",
                        tool: .init("00"),
                        artifactKinds: [.swift],
                        rules: [suffix],
                        configuration: .init(digest: .init("00"), path: "/dev/null")
                    )
                ]
            )
            let measurements = await execution.measure(subject, profile: profile)
            return (try #require(measurements.first), await measured.runs)
        } catch {
            throw Fixture.Fault(error)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a negative control that trips its rule as declared is clean evidence, and its finding is not a Quality finding`() async throws {
        let (measurement, runs) = try await measure(findingsPerFile: 1)
        #expect(runs == [["/repo/Sources/Owned.swift", "/repo/\(compound)"]])
        #expect(measurement.files == ["/repo/Sources/Owned.swift"])
        guard case .clean = measurement.verdict else {
            Issue.record("governed source must not carry the control's finding")
            return
        }
        let evidence = try #require(measurement.controls.first)
        #expect(evidence.identity == "fixture")
        #expect(evidence.actualFindings == 1)
        guard case .clean = evidence.verdict else {
            Issue.record("a control that trips as declared is clean evidence")
            return
        }
    }

    @Test(.timeLimit(.minutes(1)), arguments: [0, 2])
    func `a negative control that stops tripping its rule, or trips it differently, fails`(
        _ findings: Swift.Int
    ) async throws {
        let (measurement, _) = try await measure(findingsPerFile: findings)
        let evidence = try #require(measurement.controls.first)
        #expect(evidence.actualFindings == findings)
        guard case .findings(let reasons) = evidence.verdict else {
            Issue.record("a control that does not trip as declared must fail")
            return
        }
        #expect(reasons.map(\.code) == ["control-failed"])
    }
#endif
