#if Command
    import File_System
    import Git
    import Rule
    import Rule_Source_Policy
    import Rule_Source_Profile
    import Rule_Source_Workspace
    import Source_Linter
    import Source_Measurement
    import Source_Profile
    import Source_Repair
    import Synchronization
    import Testing

    @testable import Rule_Source

    private final class MendedRuns: Swift.Sendable {
        let count = Mutex<Swift.Int>(0)
        let corrected = Mutex<[Swift.String]>([])
    }

    private struct Mended {
        let root: Swift.String
        let subject: Rule.Source.Subject
        let paths: [Swift.String]
        let preparation: Rule.Source.Preparation
        let runs = MendedRuns()

        init(files: [Swift.String: Swift.String]) throws(Rule.Error) {
            root = Fixture.resolvedTemporaryPath("mend-\(Fixture.uniqueName())")
            let directory = Fixture.join(root, ".source")
            #expect(Fixture.makeDirectory(Fixture.join(root, "Sources")))
            #expect(Fixture.makeDirectory(directory))
            func write(_ text: Swift.String, _ path: Swift.String) {
                #expect(Fixture.makeDirectory(Fixture.parent(of: path)))
                #expect(Fixture.createFile(path, contents: Swift.Array(text.utf8)))
            }
            write("// swift-tools-version: 6.4\n", Fixture.join(root, "Package.swift"))
            write("# Example\n", Fixture.join(root, "README.md"))
            for (path, text) in files { write(text, Fixture.join(root, path)) }
            paths = (["Package.swift", "README.md"] + files.keys).sorted()
            let rootDirectory: File.Directory
            do throws(File.Path.Error) { rootDirectory = File.Directory(try File.Path(root)) } catch {
                throw .configuration("invalid fixture root \(root)")
            }
            subject = try Rule.Source.Workspace.subject(
                identity: "rule-codes/example@\(Swift.String(repeating: "a", count: 40))",
                root: rootDirectory,
                paths: paths
            )
            let policy = Rule.Source.Policy.current
            write(policy.format.document.contents, Fixture.join(directory, ".swift-format"))
            write(policy.format.repair.contents, Fixture.join(directory, ".swift-format-repair"))
            write(policy.lint.document.contents, Fixture.join(directory, ".swiftlint.yml"))
            func tool(_ name: Swift.String) throws(Rule.Error) -> (path: Swift.String, digest: Rule.Source.Profile.Digest) {
                let path = Fixture.join(directory, name)
                write("stand-in for \(name)", path)
                return (path, try Rule.Source.Application.digest(file: "\(path)"))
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

        func text(_ path: Swift.String) -> Swift.String? {
            Fixture.readBytesIfPresent(Fixture.join(root, path)).map {
                Swift.String(decoding: $0, as: Swift.UTF8.self)
            }
        }

        func remove() { Fixture.discard(root) }

        func mend(
            only: Swift.Set<Git.Path>? = nil,
            rules: Swift.Set<Swift.String> = [],
            rounds: Swift.Int = 24,
            standing: Rule.Repository.Standing? = nil
        ) async throws(Rule.Error) -> Rule.Source.Repaired {
            try await Rule.Source.Application(process: process, standing: standing, linter: linter).mend(
                subject: subject,
                bundle: .rule,
                paths: paths.compactMap(Git.Path.init(rawValue:)),
                only: only,
                rules: rules,
                preparation: preparation,
                rounds: rounds
            )
        }

        static let override = "    public override func copy(clone: Node) -> Node { super.copy(clone: clone) }\n"

        var process: Rule.Source.Engine.Process {
            .init { [self] executable, arguments, _, _ in
                func overriding(_ file: Swift.String) -> Swift.Bool {
                    Fixture.readBytesIfPresent(file).map { Swift.String(decoding: $0, as: Swift.UTF8.self) }?.contains(Self.override) == true
                }
                func text(of file: Swift.String) -> Swift.String {
                    Fixture.readBytesIfPresent(file).map { Swift.String(decoding: $0, as: Swift.UTF8.self) } ?? ""
                }
                if executable == preparation.lint.executable, !arguments.contains("--fix") {
                    let found = arguments.filter { $0.hasSuffix(".swift") }.flatMap { file in
                        var rules = overriding(file) ? ["trailing_whitespace", "unneeded_override"] : []
                        if text(of: file).contains("\u{200B}") { rules.append("invisible_character") }
                        if text(of: file).contains(" \n") { rules.append("trailing_whitespace") }
                        return rules.map { "{\"rule_id\": \"\($0)\", \"file\": \"\(file)\", \"line\": 1}" }
                    }
                    return .init(status: 0, output: "[\(found.joined(separator: ", "))]", diagnostics: "")
                }
                guard executable == preparation.lint.executable else {
                    return .init(status: 64, output: "", diagnostics: "unexpected command")
                }
                runs.corrected.withLock { rules in
                    for (index, argument) in arguments.enumerated() where argument == "--only-rule" {
                        rules.append(arguments[index + 1])
                    }
                }
                for file in arguments where file.hasSuffix(".swift") {
                    guard let bytes = Fixture.readBytesIfPresent(file) else { continue }
                    let text = Swift.String(decoding: bytes, as: Swift.UTF8.self)
                    guard
                        text.contains("LOOSE") || text.contains(Self.override) || text.contains("\u{200B}")
                            || text.contains(" \n")
                    else { continue }
                    var fixed = text
                    if arguments.contains("invisible_character") { fixed = Fixture.replacingAll("\u{200B}", with: "", in: fixed) }
                    if arguments.contains("trailing_whitespace") { fixed = Fixture.replacingAll(" \n", with: "\n", in: fixed) }
                    if arguments.contains("trailing_whitespace") { fixed = Fixture.replacingAll("LOOSE", with: "TIGHT", in: fixed) }
                    if arguments.contains("unneeded_override") { fixed = Fixture.replacingAll(Self.override, with: "", in: fixed) }
                    #expect(Fixture.createFile(file, contents: Swift.Array(fixed.utf8)))
                }
                return .init(status: 0, output: "", diagnostics: "")
            }
        }

        var linter: Rule.Source.Engine.Driver {
            let id = Rule.Source.Engine.ID("swift-linter")
            return .init(
                id: id,
                measure: { [runs] subject, engine in
                    runs.count.withLock { $0 += 1 }
                    let generated = Rule.Source.Application.generated(in: subject)
                    do throws(File.Path.Error) {
                        return .linter(
                            engine: id,
                            subject: subject,
                            rules: engine.rules,
                            generated: generated,
                            outcome: try Self.outcome(of: subject.root)
                        )
                    } catch {
                        return .init(
                            engine: id,
                            subject: subject,
                            rules: .init(active: engine.rules, applicable: []),
                            files: subject.linted(generated: generated).map(\.description),
                            verdict: .unmeasured([.init(code: "stand-in", detail: "\(error)")])
                        )
                    }
                },
                repair: { _, _ in .init(edits: [], refusals: []) }
            )
        }

        private static func sources(under root: Swift.String, _ relative: Swift.String = "") -> [Swift.String] {
            let directory = relative.isEmpty ? root : Fixture.join(root, relative)
            var found: [Swift.String] = []
            let names: [Swift.String]
            do { names = try Fixture.contents(ofDirectory: directory) } catch { names = [] }
            for name in names {
                let path = relative.isEmpty ? name : relative + "/" + name
                if Fixture.isDirectory(Fixture.join(root, path)) {
                    found += sources(under: root, path)
                } else if name.hasSuffix(".swift") {
                    found.append(path)
                }
            }
            return found
        }

        private static func outcome(of root: Swift.String) throws(File.Path.Error) -> Lint.Run.Outcome {
            let rules = Rule.Source.Bundle.rule.rules.map { Lint.Rule.ID($0.token) }
            let first = rules[0]
            let second = rules[1]
            let relative = sources(under: root).sorted().filter { path in
                let bytes = Fixture.readBytesIfPresent(root + "/" + path) ?? []
                return !Swift.String(decoding: bytes, as: Swift.UTF8.self).hasPrefix("// swift-format-ignore-file")
            }
            var findings: [Lint.Finding] = []
            var suppressed: [Lint.Finding] = []
            var repairs: [Lint.Run.Repair.Proposal] = []
            func finding(_ rule: Lint.Rule.ID, _ file: Swift.String) -> Lint.Finding {
                .init(
                    record: .init(
                        location: .init(fileID: file, filePath: "\(file)", line: 1, column: 1),
                        severity: .warning,
                        identifier: rule.underlying,
                        message: "found"
                    )
                )
            }
            for path in relative {
                let file = root + "/" + path
                let located = try File.Path(file)
                let text = Swift.String(
                    decoding: Fixture.readBytesIfPresent(file) ?? [],
                    as: Swift.UTF8.self
                )
                let lines = Fixture.components(of: text, separatedBy: "\n")
                let marked = lines.filter { $0.contains("BAD") || $0.contains("STUCK") || $0.contains("TRADE") }
                if lines.contains("OTHER") {
                    findings.append(finding(second, file))
                    repairs.append(.init(file: located, rule: second, proposal: .unchanged))
                }
                if !marked.isEmpty {
                    for line in marked {
                        if line.contains("EXCUSED") {
                            suppressed.append(finding(first, file))
                        } else {
                            findings.append(finding(first, file))
                        }
                    }
                    let fixed = Fixture.replacingAll(
                        "STUCK",
                        with: "STUCK ",
                        in: Fixture.replacingAll(
                            "TRADE",
                            with: "OTHER",
                            in: Fixture.replacingAll("BAD", with: "GOOD", in: text)
                        )
                    )
                    repairs.append(
                        .init(file: located, rule: first, proposal: .edits([.rewrite(path: .init(stringLiteral: path), contents: fixed)]))
                    )
                }
                if text.contains("CATEGORY") {
                    let asked = Lint.Rule.ID("suite per file")
                    findings.append(finding(asked, file))
                    let fixed = Fixture.replacingAll("CATEGORY", with: "SUITE", in: text)
                    repairs.append(.init(file: located, rule: asked, proposal: .edits([.rewrite(path: .init(stringLiteral: path), contents: fixed)])))
                }
                if lines.contains("BREAK") {
                    findings.append(finding(first, file))
                    repairs.append(
                        .init(
                            file: located,
                            rule: first,
                            proposal: .edits([
                                .rewrite(path: .init(stringLiteral: path), contents: "func f(_ y: Int?) {\n    guard let x = y { return }\n}\n")
                            ])
                        )
                    )
                }
                let folder = path.split(separator: "/").dropLast().joined(separator: "/")
                if lines.contains("TWO") {
                    findings.append(finding(second, file))
                    let kept = lines.filter { $0 != "TWO" }.joined(separator: "\n")
                    repairs.append(
                        .init(
                            file: located,
                            rule: second,
                            proposal: .edits([
                                .rewrite(path: .init(stringLiteral: path), contents: kept),
                                .create(path: .init(stringLiteral: folder + "/Second.swift"), contents: "let second = 2\n"),
                            ])
                        )
                    )
                } else if path.hasSuffix("/Wrong.swift") {
                    findings.append(finding(second, file))
                    repairs.append(
                        .init(
                            file: located,
                            rule: second,
                            proposal: .edits([.move(from: .init(stringLiteral: path), to: .init(stringLiteral: folder + "/Right.swift"))])
                        )
                    )
                }
            }
            let files = try relative.map { path throws(File.Path.Error) in try File.Path(root + "/" + path) }
            return .init(
                findings: findings,
                suppressed: suppressed,
                files: files,
                rules: rules,
                observations: files.flatMap { file in
                    rules.map { .init(file: file, rule: $0, coverage: .measured, applicability: .applicable) }
                },
                repairs: repairs,
                controls: rules.map {
                    .init(
                        identity: .init("control of " + $0.underlying),
                        rule: $0,
                        expectation: .clean,
                        actualFindings: 0,
                        coverage: .measured
                    )
                }
            )
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend applies a rewrite, a rename and a split, and SwiftLint's correction, in one pass over the package`() async throws {
        let package = try Mended(files: [
            "Sources/A.swift": "let a = \"BAD\"\n",
            "Sources/Wrong.swift": "let right = 1\n",
            "Sources/First.swift": "let first = 1\nTWO\n",
            "Sources/L.swift": "let l = LOOSE\n",
            "Sources/Clean.swift": "let clean = 1\n",
        ])

        let repaired = try await package.mend()

        #expect(repaired.rewritten == ["Sources/A.swift", "Sources/First.swift", "Sources/L.swift"])
        #expect(repaired.added == ["Sources/Second.swift"])
        #expect(repaired.moved == [.init(from: "Sources/Wrong.swift", to: "Sources/Right.swift")])
        #expect(repaired.deleted.isEmpty)
        #expect(repaired.declined.isEmpty)
        #expect(repaired.changed)
        #expect(package.text("Sources/A.swift") == "let a = \"GOOD\"\n")
        #expect(package.text("Sources/Wrong.swift") == nil)
        #expect(package.text("Sources/Right.swift") == "let right = 1\n")
        #expect(package.text("Sources/First.swift") == "let first = 1\n")
        #expect(package.text("Sources/Second.swift") == "let second = 2\n")
        #expect(package.text("Sources/L.swift") == "let l = TIGHT\n")
        #expect(package.text("Sources/Clean.swift") == "let clean = 1\n")
        #expect(package.text("README.md") == "# Example\n")
        #expect(!Fixture.exists(Fixture.join(package.root, ".source/repair")))
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend escapes an invisible character in a literal and removes one outside a literal`() async throws {
        let package = try Mended(files: [
            "Sources/Plain.swift": "let plain = \"a\u{200B}b\"\n",
            "Sources/Raw.swift": "let raw = #\"a\u{200B}b\"#\n",
            "Sources/Multi.swift": "let multi = \"\"\"\n    a\u{200B}b\n    \"\"\"\n",
            "Sources/Outside.swift": "// a\u{200B}b\nlet outside = 1\n",
        ])

        let repaired = try await package.mend()

        #expect(repaired.declined.isEmpty)
        #expect(package.text("Sources/Plain.swift") == "let plain = \"a\\u{200B}b\"\n")
        #expect(package.text("Sources/Raw.swift") == "let raw = #\"a\\#u{200B}b\"#\n")
        #expect(package.text("Sources/Multi.swift") == "let multi = \"\"\"\n    a\\u{200B}b\n    \"\"\"\n")
        #expect(package.text("Sources/Outside.swift") == "// ab\nlet outside = 1\n")
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend leaves a literal it cannot keep and names the file`() async throws {
        let regex = "let regex = /a\u{200B}b/\n"
        let trailing = "let multi = \"\"\"\n    a \n    \"\"\"\n"
        let package = try Mended(files: ["Sources/Regex.swift": regex, "Sources/Trailing.swift": trailing])

        let repaired = try await package.mend()

        #expect(package.text("Sources/Regex.swift") == regex)
        #expect(package.text("Sources/Trailing.swift") == trailing)
        #expect(repaired.declined.map(\.file).sorted() == ["Sources/Regex.swift", "Sources/Trailing.swift"])
        #expect(repaired.declined.allSatisfy { $0.reason.contains("string literal") })
        package.remove()
    }

    private func fork(of files: [(path: Swift.String, text: Swift.String)]) -> Rule.Repository.Standing {
        .init(kind: "fork", upstream: Rule.Source.Surface.upstream(of: files))
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend renames no file of a fork's upstream, and renames the fork's own`() async throws {
        let standing = fork(of: [(path: "Sources/Core/Wrong.swift", text: "public struct Wrong {}\n")])
        let package = try Mended(files: [
            "Sources/Core/Wrong.swift": "public struct Wrong {}\n",
            "Sources/Own/Wrong.swift": "let own = 1\n",
        ])

        let repaired = try await package.mend(standing: standing)

        #expect(repaired.moved == [.init(from: "Sources/Own/Wrong.swift", to: "Sources/Own/Right.swift")])
        #expect(package.text("Sources/Core/Wrong.swift") == "public struct Wrong {}\n")
        #expect(repaired.declined.map(\.file) == ["Sources/Core/Wrong.swift"])
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend keeps an override of a fork's upstream, applies the other corrections, and removes the fork's own override`() async throws {
        let kept = "public class Text: Node {\n\(Mended.override)}\n"
        let own = "public class Own: Node {\n\(Mended.override)}\n"
        let package = try Mended(files: ["Sources/Core/Text.swift": kept + "let l = LOOSE\n", "Sources/Core/Own.swift": own])

        let repaired = try await package.mend(standing: fork(of: [(path: "Sources/Core/Text.swift", text: kept)]))

        #expect(package.text("Sources/Core/Text.swift") == kept + "let l = TIGHT\n")
        #expect(package.text("Sources/Core/Own.swift") == "public class Own: Node {\n}\n")
        #expect(repaired.declined.map(\.file) == ["Sources/Core/Text.swift"])
        #expect(repaired.declined.first?.reason.contains("'unneeded_override'") == true)
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend changes no file that a fork keeps as its upstream has it, and repairs one that differs by a byte`() async throws {
        let text = "let a = \"BAD\"\nlet l = LOOSE\n"
        let package = try Mended(files: ["Sources/Kept/A.swift": text, "Sources/Kept/B.swift": text + "\n"])
        let upstream = [(path: "Sources/Kept/A.swift", text: text), (path: "Sources/Kept/B.swift", text: text)]
        let readme = "## What is kept from Box 1.0.0\n\n- `Sources/Kept`: another fork needs it.\n"
        var surface = Rule.Source.Surface.upstream(of: upstream)
        surface.kept = Rule.Source.Surface.Kept(readme: readme).files(of: upstream) { package.text($0) }
        #expect(surface.kept == ["Sources/Kept/A.swift"])

        let repaired = try await package.mend(standing: .init(kind: "fork", upstream: surface))

        #expect(package.text("Sources/Kept/A.swift") == text)
        #expect(repaired.rewritten == ["Sources/Kept/B.swift"])
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend removes an unneeded override in a repository of another class`() async throws {
        let text = "public class Text: Node {\n\(Mended.override)}\n"
        let package = try Mended(files: ["Sources/Core/Text.swift": text])
        let upstream = Rule.Source.Surface.upstream(of: [(path: "Sources/Core/Text.swift", text: text)])

        _ = try await package.mend(standing: .init(kind: "atom", upstream: upstream))

        #expect(package.text("Sources/Core/Text.swift") == "public class Text: Node {\n}\n")
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend with a selection of files repairs those and the files their repairs make, and no other`() async throws {
        let package = try Mended(files: [
            "Sources/A.swift": "let a = \"BAD\"\n",
            "Sources/B.swift": "let b = \"BAD\"\n",
            "Sources/First.swift": "let first = 1\nTWO\n",
            "Sources/L.swift": "let l = LOOSE\n",
            "Sources/M.swift": "let m = LOOSE\n",
            "Sources/Wrong.swift": "let right = 1\n",
        ])

        let repaired = try await package.mend(only: ["Sources/A.swift", "Sources/First.swift", "Sources/L.swift"])

        #expect(repaired.rewritten == ["Sources/A.swift", "Sources/First.swift", "Sources/L.swift"])
        #expect(repaired.added == ["Sources/Second.swift"])
        #expect(repaired.moved.isEmpty)
        #expect(package.text("Sources/A.swift") == "let a = \"GOOD\"\n")
        #expect(package.text("Sources/B.swift") == "let b = \"BAD\"\n")
        #expect(package.text("Sources/L.swift") == "let l = TIGHT\n")
        #expect(package.text("Sources/M.swift") == "let m = LOOSE\n")
        #expect(package.text("Sources/Wrong.swift") == "let right = 1\n")
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend holds the linter to the files it reads, not a generated file`() async throws {
        let package = try Mended(files: [
            "Sources/A.swift": "let a = \"BAD\"\n",
            "Sources/Generated.swift": "// swift-format-ignore-file\nlet generated = \"BAD\"\n",
        ])

        let repaired = try await package.mend()

        #expect(repaired.rewritten == ["Sources/A.swift"])
        #expect(package.text("Sources/A.swift") == "let a = \"GOOD\"\n")
        #expect(package.text("Sources/Generated.swift") == "// swift-format-ignore-file\nlet generated = \"BAD\"\n")
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend gives a file the repairs of two rules in two rounds`() async throws {
        let package = try Mended(files: ["Sources/Both.swift": "let both = \"BAD\"\nTWO\n"])

        let repaired = try await package.mend()

        #expect(repaired.rewritten == ["Sources/Both.swift"])
        #expect(repaired.added == ["Sources/Second.swift"])
        #expect(package.text("Sources/Both.swift") == "let both = \"GOOD\"\n")
        #expect(package.runs.count.withLock { $0 } == 3)
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend takes back a repair that clears no finding, names it, and keeps the others`() async throws {
        let package = try Mended(files: [
            "Sources/A.swift": "let a = \"BAD\"\n",
            "Sources/C.swift": "let c = \"STUCK\"\n",
        ])

        let repaired = try await package.mend()

        #expect(repaired.rewritten == ["Sources/A.swift"])
        #expect(repaired.declined.map(\.file) == ["Sources/C.swift"])
        #expect(repaired.declined.first?.reason.contains("cleared no finding") == true)
        #expect(package.text("Sources/C.swift") == "let c = \"STUCK\"\n")
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend takes back a repair that puts another rule's finding in the place of its own`() async throws {
        let package = try Mended(files: ["Sources/T.swift": "TRADE\n"])

        let repaired = try await package.mend()

        #expect(!repaired.changed)
        #expect(repaired.declined.map(\.file) == ["Sources/T.swift"])
        #expect(repaired.declined.first?.reason.contains("a finding of another rule") == true)
        #expect(package.text("Sources/T.swift") == "TRADE\n")
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend takes back a repair that leaves a guard without its else, and names the rule and the file`() async throws {
        let package = try Mended(files: [
            "Sources/G.swift": "BREAK\n",
            "Sources/A.swift": "let a = \"BAD\"\n",
        ])

        let repaired = try await package.mend()

        #expect(repaired.rewritten == ["Sources/A.swift"])
        #expect(repaired.declined.map(\.file) == ["Sources/G.swift"])
        #expect(repaired.declined.first?.reason.contains("'\(Rule.Source.Bundle.rule.rules[0].token)'") == true)
        #expect(repaired.declined.first?.reason.contains("Sources/G.swift") == true)
        #expect(package.text("Sources/G.swift") == "BREAK\n")
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend leaves a rule's findings in a file where one of them is suppressed`() async throws {
        let package = try Mended(files: ["Sources/E.swift": "let e = \"BAD\"\nlet f = \"BAD\" // EXCUSED\n"])

        let repaired = try await package.mend()

        #expect(!repaired.changed)
        #expect(repaired.declined.map(\.file) == ["Sources/E.swift"])
        #expect(repaired.declined.first?.reason.contains("suppressed") == true)
        #expect(package.text("Sources/E.swift") == "let e = \"BAD\"\nlet f = \"BAD\" // EXCUSED\n")
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend of a package with nothing to repair changes nothing and measures once`() async throws {
        let package = try Mended(files: ["Sources/Clean.swift": "let clean = 1\n"])

        let repaired = try await package.mend()

        #expect(repaired == .init(rewritten: [], declined: []))
        #expect(package.runs.count.withLock { $0 } == 1)
        #expect(package.text("Sources/Clean.swift") == "let clean = 1\n")
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend stops after its rounds and applies what it has`() async throws {
        let package = try Mended(files: ["Sources/Both.swift": "let both = \"BAD\"\nTWO\n"])

        let repaired = try await package.mend(rounds: 1)

        #expect(repaired.rewritten == ["Sources/Both.swift"])
        #expect(repaired.added.isEmpty)
        #expect(package.text("Sources/Both.swift") == "let both = \"GOOD\"\nTWO\n")
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend refuses a preparation made for another subject`() async throws {
        let package = try Mended(files: ["Sources/A.swift": "let a = \"BAD\"\n"])
        let other = try Mended(files: ["Sources/A.swift": "let a = \"BAD\"\n", "Sources/B.swift": "let b = 1\n"])

        await #expect(throws: Rule.Error.self) {
            _ = try await Rule.Source.Application(process: package.process).mend(
                subject: package.subject,
                bundle: .rule,
                paths: package.paths.compactMap(Git.Path.init(rawValue:)),
                preparation: other.preparation
            )
        }
        #expect(package.text("Sources/A.swift") == "let a = \"BAD\"\n")
        package.remove()
        other.remove()
    }

    @Test
    func `an edit is refused when it lands on a file, leaves the package, or names no Swift source`() {
        let state: [Swift.String: [Swift.UInt8]] = [
            "Sources/A.swift": Swift.Array("a".utf8),
            "Sources/B.swift": Swift.Array("b".utf8),
        ]
        func changes(
            _ edits: [Rule.Source.Repair.Evidence.Edit]
        ) -> Result<[Swift.String: [Swift.UInt8]?], Rule.Source.Repaired.Refusal> {
            Rule.Source.Application.changes(of: edits, prefix: "/scratch/", in: state)
        }

        #expect(throws: Rule.Source.Repaired.Refusal.self) {
            try changes([.move(from: "Sources/A.swift", to: "Sources/B.swift")]).get()
        }
        #expect(throws: Rule.Source.Repaired.Refusal.self) {
            try changes([.move(from: "Sources/A.swift", to: "Sources/b.swift")]).get()
        }
        #expect(throws: Rule.Source.Repaired.Refusal.self) {
            try changes([.create(path: "Sources/A.swift", contents: "x")]).get()
        }
        #expect(throws: Rule.Source.Repaired.Refusal.self) {
            try changes([.create(path: "../Outside.swift", contents: "x")]).get()
        }
        #expect(throws: Rule.Source.Repaired.Refusal.self) {
            try changes([.create(path: "/etc/Outside.swift", contents: "x")]).get()
        }
        #expect(throws: Rule.Source.Repaired.Refusal.self) {
            try changes([.rewrite(path: "README.md", contents: "x")]).get()
        }
        #expect(throws: Rule.Source.Repaired.Refusal.self) {
            try changes([.delete(path: "Sources/Missing.swift")]).get()
        }
    }

    @Test
    func `a move is refused onto a name another file of the same target has`() throws {
        let state: [Swift.String: [Swift.UInt8]] = [
            "Sources/Coder/Map/Coding+map.swift": Swift.Array("a".utf8),
            "Sources/Coder/Optic/Coding+Optic.swift": Swift.Array("b".utf8),
            "Sources/Other/Coding where Self is Copyable.swift": Swift.Array("c".utf8),
        ]
        let name = "Coding where Self is ~Copyable.swift"

        #expect(throws: Rule.Source.Repaired.Refusal.self) {
            try Rule.Source.Application.changes(
                of: [
                    .move(from: "Sources/Coder/Map/Coding+map.swift", to: "Sources/Coder/Map/" + name),
                    .move(from: "Sources/Coder/Optic/Coding+Optic.swift", to: "Sources/Coder/Optic/" + name.lowercased()),
                ],
                prefix: "/scratch/",
                in: state
            ).get()
        }
        let elsewhere = try Rule.Source.Application.changes(
            of: [.move(from: "Sources/Coder/Map/Coding+map.swift", to: "Sources/Coder/Map/Coding where Self is Copyable.swift")],
            prefix: "/scratch/",
            in: state
        ).get()
        #expect(elsewhere["Sources/Coder/Map/Coding where Self is Copyable.swift"] == .some(Swift.Array("a".utf8)))
    }

    @Test
    func `an edit's changes name each file it writes, moves or removes`() throws {
        let state: [Swift.String: [Swift.UInt8]] = [
            "Sources/A.swift": Swift.Array("a".utf8),
            "Sources/B.swift": Swift.Array("b".utf8),
        ]

        let changes = try Rule.Source.Application.changes(
            of: [
                .move(from: "/scratch/Sources/A.swift", to: "Sources/C.swift"),
                .rewrite(path: "Sources/C.swift", contents: "c"),
                .delete(path: "Sources/B.swift"),
                .create(path: "Sources/B.swift", contents: "again"),
            ],
            prefix: "/scratch/",
            in: state
        ).get()

        #expect(changes.count == 3)
        #expect(changes["Sources/A.swift"] == .some(nil))
        #expect(changes["Sources/C.swift"] == .some(Swift.Array("c".utf8)))
        #expect(changes["Sources/B.swift"] == .some(Swift.Array("again".utf8)))
    }

    @Test(.timeLimit(.minutes(1)))
    func `unlist asks Git to take the paths out of its index, and nothing for no path`() async throws {
        let calls = Mutex<[[Swift.String]]>([])
        let application = Rule.Source.Application(
            process: .init { executable, arguments, directory, _ in
                calls.withLock { $0.append([executable, directory] + arguments) }
                return .init(status: arguments.contains("Sources/Bad.swift") ? 1 : 0, output: "", diagnostics: "refused")
            }
        )

        try await application.unlist([], root: "/package", git: "/usr/bin/git")
        try await application.unlist(["Sources/A.swift", "Sources/B.swift"], root: "/package", git: "/usr/bin/git")
        await #expect(throws: Rule.Error.self) {
            try await application.unlist(["Sources/Bad.swift"], root: "/package", git: "/usr/bin/git")
        }

        #expect(
            calls.withLock { $0 } == [
                [
                    "/usr/bin/git", "/package", "rm", "--cached", "--quiet", "--ignore-unmatch", "--", "Sources/A.swift",
                    "Sources/B.swift",
                ],
                ["/usr/bin/git", "/package", "rm", "--cached", "--quiet", "--ignore-unmatch", "--", "Sources/Bad.swift"],
            ]
        )
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend asks SwiftLint to correct the policy's rules but those whose correction can break the build`() async throws {
        let package = try Mended(files: ["Sources/L.swift": "let l = LOOSE\n"])

        _ = try await package.mend()

        let corrected = package.runs.corrected.withLock { $0 }
        #expect(corrected.contains("duplicate_imports"))
        #expect(corrected.contains("vertical_whitespace_between_cases"))
        #expect(!corrected.contains("syntactic_sugar"))
        #expect(!corrected.contains("redundant_nil_coalescing"))
        let policy = Rule.Source.Policy.current
        #expect(policy.lint.rules.map(\.token).contains("syntactic_sugar"))
        #expect(policy.lint.rules.map(\.token).contains("redundant_nil_coalescing"))
        #expect(policy.lint.correctable.count == policy.lint.rules.count - 2)
        package.remove()
    }

    @Test
    func `a superfluous SwiftLint directive loses the rule it names, and goes when it names no other`() {
        let text = """
            // swiftlint:disable:next force_cast
            // REASON: the cast is checked above.
            let a = b as! C
            let d = e // swiftlint:disable:this force_try identifier_name
            // swiftlint:disable type_body_length
            struct S {}
            // swiftlint:enable type_body_length
            """
        let mended = Rule.Source.Application.withoutSuperfluousDisables(
            text,
            [(1, "force_cast"), (4, "force_try"), (5, "type_body_length")]
        )
        #expect(mended == "let a = b as! C\nlet d = e // swiftlint:disable:this identifier_name\nstruct S {}")
    }

    @Test
    func `SwiftLint's report names the directive's line and the rule its reason quotes`() {
        let output = """
            [{"character":4,"file":"/scratch/Sources/A.swift","line":3,\
            "reason":"SwiftLint rule 'force_cast' did not trigger a violation in the disabled region; remove the disable command",\
            "rule_id":"superfluous_disable_command","severity":"Warning","type":"Superfluous Disable Command"},\
            {"character":1,"file":"/scratch/Sources/A.swift","line":9,"reason":"Force casts should be avoided",\
            "rule_id":"force_cast","severity":"Error","type":"Force Cast"}]
            """
        let found = Rule.Source.Application.superfluousDisables(in: output, prefix: "/scratch/")
        #expect(found.keys.sorted() == ["Sources/A.swift"])
        #expect(found["Sources/A.swift"]?.map(\.line) == [3])
        #expect(found["Sources/A.swift"]?.map(\.rule) == ["force_cast"])
        #expect(Rule.Source.Application.superfluousDisables(in: "not json", prefix: "/scratch/").isEmpty)
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend names the rule, the file and the lines of each repair`() async throws {
        let package = try Mended(files: ["Sources/First.swift": "let first = 1\nTWO\nlet third = 3\n"])
        let rule = Rule.Source.Bundle.rule.rules[1].token

        let repaired = try await package.mend()

        #expect(
            repaired.repairs == [
                .init(rule: rule, file: "Sources/First.swift", lines: [2]),
                .init(rule: rule, file: "Sources/Second.swift", lines: []),
            ]
        )
        #expect(package.text("Sources/First.swift") == "let first = 1\nlet third = 3\n")
        package.remove()
    }

    @Test
    func `the lines of a repair are those of the file before it that it changed or removed`() {
        func lines(_ before: Swift.String?, _ after: Swift.String?) -> [Swift.Int] {
            Rule.Source.Repaired.Repair.lines(
                before: before.map { Swift.Array($0.utf8) },
                after: after.map { Swift.Array($0.utf8) }
            )
        }
        #expect(lines("a\nb\nc\n", "a\nc\n") == [2])
        #expect(lines("a\nb\nc\nd\n", "a\nB\nc\n") == [2, 4])
        #expect(lines("a\nb\n", "a\nx\nb\n") == [])
        #expect(lines("a\nb\n", nil) == [1, 2])
        #expect(lines(nil, "a\n") == [])
        #expect(Rule.Source.Repaired.Repair(rule: "r", file: "f", lines: [7, 3, 8, 9]).spans == "3, 7-9")
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend without a named rule leaves an old test file alone, whole package or changed files`() async throws {
        let old = "let suite = \"CATEGORY\"\n"
        let package = try Mended(files: ["Tests/T Tests/A Tests.swift": old, "Sources/A.swift": "let a = \"BAD\"\n"])

        let changed = try await package.mend(only: ["Tests/T Tests/A Tests.swift"])
        #expect(!changed.changed)

        let whole = try await package.mend()
        #expect(whole.rewritten == ["Sources/A.swift"])
        #expect(package.text("Tests/T Tests/A Tests.swift") == old)
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend with a named rule runs that rule's repair and no other`() async throws {
        let package = try Mended(files: [
            "Tests/T Tests/A Tests.swift": "let suite = \"CATEGORY\"\n",
            "Sources/A.swift": "let a = \"BAD\"\n",
            "Sources/L.swift": "let l = LOOSE\n",
        ])

        let repaired = try await package.mend(rules: ["suite per file"])

        #expect(repaired.rewritten == ["Tests/T Tests/A Tests.swift"])
        #expect(package.text("Tests/T Tests/A Tests.swift") == "let suite = \"SUITE\"\n")
        package.remove()
    }

    @Test(.timeLimit(.minutes(1)))
    func `mend refuses a name that is no rule`() async throws {
        let package = try Mended(files: ["Sources/A.swift": "let a = 1\n"])
        await #expect(throws: Rule.Error.self) { try await package.mend(rules: ["suite per fil"]) }
        package.remove()
    }

    @Suite
    struct `Rule.Source.Application.unlinted Tests` {
        @Test
        func `the changed files and the manifests are linted, every other file is not`() throws {
            let fixture = try Mended(files: ["Package.swift": "", "Sources/A.swift": "", "Sources/B.swift": ""])
            let changed = try #require(Git.Path(rawValue: "Sources/A.swift"))
            let unchanged = try #require(Git.Path(rawValue: "Sources/B.swift"))
            #expect(Rule.Source.Application.unlinted(in: fixture.subject, only: [changed]) == [unchanged])
        }
    }
#endif
