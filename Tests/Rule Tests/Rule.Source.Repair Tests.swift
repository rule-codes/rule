#if Command
    import File_System
    import Git
    import Rule
    import Rule_Source_Policy
    import Rule_Source_Workspace
    import Source_Measurement
    import Source_Profile
    import Source_Repair
    import Synchronization
    import Testing

    @testable import Rule_Source

    private struct Package {
        let root: Swift.String
        let subject: Rule.Source.Subject
        let preparation: Rule.Source.Preparation

        init(files: [Swift.String: Swift.String]) throws(Rule.Error) {
            root = Fixture.resolvedTemporaryPath("repair-\(Fixture.uniqueName())")
            let directory = Fixture.join(root, ".source")
            #expect(Fixture.makeDirectory(Fixture.join(root, "Sources")))
            #expect(Fixture.makeDirectory(directory))
            func write(_ text: Swift.String, _ path: Swift.String) {
                #expect(Fixture.createFile(path, contents: Swift.Array(text.utf8)))
            }
            write("// swift-tools-version: 6.4\n", Fixture.join(root, "Package.swift"))
            for (path, text) in files { write(text, Fixture.join(root, path)) }
            let rootDirectory: File.Directory
            do throws(File.Path.Error) { rootDirectory = File.Directory(try File.Path(root)) } catch {
                throw .configuration("invalid fixture root \(root)")
            }
            subject = try Rule.Source.Workspace.subject(
                identity: "rule-codes/example@\(Swift.String(repeating: "a", count: 40))",
                root: rootDirectory,
                paths: ["Package.swift"] + files.keys
            )
            let policy = Rule.Source.Policy.current
            write(policy.format.document.contents, Fixture.join(directory, ".swift-format"))
            write(policy.format.repair.contents, Fixture.join(directory, ".swift-format-repair"))
            write(policy.lint.document.contents, Fixture.join(directory, ".swiftlint.yml"))
            func tool(_ name: Swift.String) throws(Rule.Error) -> (path: Swift.String, digest: Rule.Source.Profile.Digest) {
                let path = Fixture.join(directory, name)
                write("stand-in for \(name)", path)
                return (path, try Rule.Source.Application.digest(file: path))
            }
            let format = try tool("swift-format")
            let swiftLint = try tool("swiftlint")
            let linter = try tool("swift-linter")
            let prepared: File.Directory
            do throws(File.Path.Error) {
                prepared = try File.Directory(validating: directory)
            } catch {
                throw .configuration("invalid fixture directory \(directory)")
            }
            preparation = .init(
                policyRevision: policy.revision,
                binding: .package(subject.binding),
                format: .init(executable: format.path, tool: format.digest),
                lint: .init(executable: swiftLint.path, tool: .init(origin: .local, digest: swiftLint.digest)),
                linter: .init(executable: linter.path, tool: .init(origin: .local, digest: linter.digest)),
                directory: prepared,
                profiles: [:],
                verifiedProfiles: []
            )
        }

        func text(_ path: Swift.String) -> Swift.String {
            Swift.String(
                decoding: Fixture.readBytesIfPresent(Fixture.join(root, path)) ?? [],
                as: Swift.UTF8.self
            )
        }

        func remove() { Fixture.discard(root) }
    }

    private final class Format: Sendable {
        let commands = Mutex<[[Swift.String]]>([])

        var process: Rule.Source.Engine.Process {
            .init { [self] _, arguments, _, _ in
                commands.withLock { $0.append(arguments) }
                switch arguments.first {
                case "lint":
                    var diagnostics = ""
                    for file in arguments.dropFirst(4) {
                        guard let bytes = Fixture.readBytesIfPresent(file) else {
                            return .init(status: 2, output: "", diagnostics: "cannot read \(file)")
                        }
                        let text = Swift.String(decoding: bytes, as: Swift.UTF8.self)
                        if text.contains("BAD") || text.contains("STUCK") {
                            diagnostics += "\(file):1:1: error: [Spacing] remove 1 space\n"
                        }
                    }
                    return .init(status: diagnostics.isEmpty ? 0 : 1, output: "", diagnostics: diagnostics)

                case "format":
                    guard let file = arguments.last, let bytes = Fixture.readBytesIfPresent(file) else {
                        return .init(status: 2, output: "", diagnostics: "cannot read the file")
                    }
                    return .init(
                        status: 0,
                        output: Fixture.replacingAll(
                            "BAD",
                            with: "GOOD",
                            in: Swift.String(decoding: bytes, as: Swift.UTF8.self)
                        ),
                        diagnostics: ""
                    )

                default:
                    return .init(status: 64, output: "", diagnostics: "unexpected command")
                }
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `repair rewrites each file whose rewrite leaves no finding, and only those`() async throws {
        let package = try Package(files: [
            "Sources/A.swift": "let a = \"BAD\"\n",
            "Sources/B.swift": "let b = 1\n",
            "Sources/C.swift": "let c = \"STUCK BAD\"\n",
        ])
        let format = Format()

        let repaired = try await Rule.Source.Application(process: format.process).repair(
            subject: package.subject,
            bundle: .rule,
            preparation: package.preparation
        )

        #expect(repaired.rewritten == ["Sources/A.swift"])
        #expect(
            repaired.declined == [
                .init(
                    file: "Sources/C.swift",
                    reason: "its rewrite still has findings under the repair configuration"
                )
            ]
        )
        #expect(package.text("Sources/A.swift") == "let a = \"GOOD\"\n")
        #expect(package.text("Sources/B.swift") == "let b = 1\n")
        #expect(package.text("Sources/C.swift") == "let c = \"STUCK BAD\"\n")
        #expect(!Fixture.exists(Fixture.join(package.root, ".source/repair")))
        let configurations = Set(
            try format.commands.withLock { $0 }.map { try File.Path($0[$0.count > 3 && $0[0] == "lint" ? 3 : 2]) }
        )
        #expect(configurations == [try File.Path(Fixture.join(package.root, ".source/.swift-format-repair"))])
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `repair of a package with nothing to repair runs no rewrite and changes nothing`() async throws {
        let package = try Package(files: ["Sources/B.swift": "let b = 1\n"])
        let format = Format()

        let repaired = try await Rule.Source.Application(process: format.process).repair(
            subject: package.subject,
            bundle: .rule,
            preparation: package.preparation
        )

        #expect(repaired == .init(rewritten: [], declined: []))
        #expect(format.commands.withLock { $0 }.map(\.first) == ["lint"])
        #expect(package.text("Sources/B.swift") == "let b = 1\n")
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `repair leaves every file alone when no rewrite clears its findings`() async throws {
        let package = try Package(files: ["Sources/C.swift": "let c = \"STUCK\"\n"])

        let repaired = try await Rule.Source.Application(process: Format().process).repair(
            subject: package.subject,
            bundle: .rule,
            preparation: package.preparation
        )

        #expect(repaired.rewritten.isEmpty)
        #expect(package.text("Sources/C.swift") == "let c = \"STUCK\"\n")
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `repair refuses a preparation made for another subject`() async throws {
        let package = try Package(files: ["Sources/A.swift": "let a = \"BAD\"\n"])
        let other = try Package(files: ["Sources/A.swift": "let a = \"BAD\"\n", "Sources/B.swift": "let b = 1\n"])

        await #expect(throws: Rule.Error.self) {
            _ = try await Rule.Source.Application(process: Format().process).repair(
                subject: package.subject,
                bundle: .rule,
                preparation: other.preparation
            )
        }
        #expect(package.text("Sources/A.swift") == "let a = \"BAD\"\n")
        package.remove()
        other.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `repair refuses a preparation whose tool changed since it was made`() async throws {
        let package = try Package(files: ["Sources/A.swift": "let a = \"BAD\"\n"])
        #expect(
            Fixture.createFile(package.preparation.format.executable, contents: Swift.Array("another tool".utf8))
        )

        await #expect(throws: Rule.Error.self) {
            _ = try await Rule.Source.Application(process: Format().process).repair(
                subject: package.subject,
                bundle: .rule,
                preparation: package.preparation
            )
        }
        #expect(package.text("Sources/A.swift") == "let a = \"BAD\"\n")
        package.remove()
    }

    @Test
    func `a measurement of the staged copy is reported at the subject's own paths`() throws {
        let package = try Package(files: ["Sources/A.swift": "let a = 1\n"])
        let rule = Rule.Source.Check.ID(engine: .init("swift-format"), token: "format")
        let scratch = "/scratch/repair"
        let staged = scratch + "/Sources/A.swift"
        let measurement = Rule.Source.Measurement(
            engine: rule.engine,
            subject: .init(identity: package.subject.identity, root: scratch, artifacts: package.subject.artifacts),
            rules: .init(active: [rule], applicable: [rule]),
            files: [staged],
            observations: [.init(file: staged, rule: rule, applicable: true, coverage: .measured)],
            repairs: [.init(file: staged, rule: rule, disposition: .refused(.init(code: "unavailable", detail: staged)))],
            verdict: .findings([
                .init(
                    rule: rule,
                    diagnostic: .init(
                        location: .init(fileID: staged, filePath: "\(staged)", line: 3, column: 5),
                        severity: .error,
                        identifier: "Spacing",
                        message: "remove 1 space"
                    ),
                    repair: .unavailable(.init(code: "unavailable", detail: staged))
                )
            ])
        )

        let relocated = Rule.Source.Application.relocated(measurement, from: scratch, to: package.subject)

        let own = package.root + "/Sources/A.swift"
        #expect(relocated.subject == package.subject)
        #expect(relocated.files == [own])
        #expect(relocated.observations.map(\.file) == [own])
        #expect(relocated.repairs.map(\.file) == [own])
        guard case .findings(let findings) = relocated.verdict, let finding = findings.first else {
            Issue.record("the relocated measurement lost its finding")
            return
        }
        #expect(finding.diagnostic.location.file.path?.string == own)
        #expect(finding.diagnostic.location.file.id == own)
        #expect(finding.diagnostic.message == "remove 1 space")
        #expect(finding.repair == .unavailable(.init(code: "unavailable", detail: own)))
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `the rules are what the pinned swift-linter prints for the bundle, the kind and the repository`() async throws {
        let package = try Package(files: ["Sources/A.swift": "let a = 1\n"])
        let calls = Mutex<[(executable: Swift.String, arguments: [Swift.String], repository: Swift.String?)]>([])
        let linter = Rule.Source.Engine.Process { executable, arguments, _, environment in
            calls.withLock { $0.append((executable, arguments, environment[Rule.Repository.Coordinate.variable])) }
            return .init(status: 0, output: "bundle rule: 1 rules\n", diagnostics: "")
        }
        let application = Rule.Source.Application(process: linter)

        let every = try await application.rules(subject: package.subject, bundle: .rule, preparation: package.preparation)
        let tests = try await application.rules(
            subject: package.subject,
            bundle: .product,
            kinds: [.test],
            preparation: package.preparation
        )
        let short = try await application.rules(
            subject: package.subject,
            bundle: .rule,
            kinds: [.manifest, .source],
            brief: true,
            preparation: package.preparation
        )

        #expect(every == "bundle rule: 1 rules\n")
        #expect(tests == every)
        #expect(short == every)
        let made = calls.withLock { $0 }
        #expect(made.map(\.arguments) == [["--catalog", "rule"], ["--catalog", "product", "test"], ["--catalog", "rule", "manifest", "source", "brief"]])
        #expect(made.allSatisfy { $0.executable == package.preparation.linter.executable })
        #expect(made.allSatisfy { $0.repository == "rule-codes/example" })
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `a pinned swift-linter that cannot print its rules is an error that says what is needed`() async throws {
        let package = try Package(files: ["Sources/A.swift": "let a = 1\n"])
        let linter = Rule.Source.Engine.Process { _, _, _, _ in
            .init(status: 1, output: "", diagnostics: "error: unknown option '--catalog'")
        }

        await #expect {
            _ = try await Rule.Source.Application(process: linter).rules(
                subject: package.subject,
                bundle: .rule,
                preparation: package.preparation
            )
        } throws: { error in
            "\(error)".contains("unknown option '--catalog'") && "\(error)".contains("published with --catalog")
        }
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `the rules are refused for a preparation made for another subject`() async throws {
        let package = try Package(files: ["Sources/A.swift": "let a = 1\n"])
        let other = try Package(files: ["Sources/A.swift": "let a = 1\n", "Sources/B.swift": "let b = 1\n"])
        let linter = Rule.Source.Engine.Process { _, _, _, _ in .init(status: 0, output: "rules\n", diagnostics: "") }

        await #expect(throws: Rule.Error.self) {
            _ = try await Rule.Source.Application(process: linter).rules(
                subject: package.subject,
                bundle: .rule,
                preparation: other.preparation
            )
        }
        package.remove()
        other.remove()
    }
#endif
