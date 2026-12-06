import File_System
import Rule_Model
import Rule_Source_Policy
import Rule_Source_Profile
import Rule_Source_Workspace
import Source_Measurement
import Source_Profile
import Source_Repair
import Synchronization
import Testing

@testable import Rule_Source

/// `Rule.Source.Application.mend` over a package on disk, with stand-ins
/// for the linter runner and for SwiftLint.
///
/// The stand-in linter reports in the runner's own format. Its first rule
/// finds `BAD` and `STUCK` in a file's text: its repair turns `BAD` into
/// `GOOD`, and adds a space after `STUCK`, which clears nothing. A finding on
/// a line that holds `EXCUSED` is a suppressed one. Its second rule finds a
/// file named `Wrong.swift`, which its repair moves to `Right.swift`, and a
/// line `TWO`, which its repair takes out into a new file `Second.swift`.
/// A line `TRADE` is a finding of the first rule whose repair writes `OTHER`,
/// a finding of the second rule.
/// The stand-in SwiftLint's `--fix` turns `LOOSE` into `TIGHT`.
/// Like the linter, the stand-in does not read a file that begins with
/// `// swift-format-ignore-file`.
private final class MendedRuns: Swift.Sendable {
    let count = Mutex<Swift.Int>(0)
    let corrected = Mutex<[Swift.String]>([])
}

private struct Mended {
    let root: Swift.String
    let subject: Source.Subject
    let paths: [Swift.String]
    let preparation: Rule.Source.Preparation
    let runs = MendedRuns()

    init(files: [Swift.String: Swift.String]) throws(Rule.Error) {
        root = MainFixtureFiles.resolvedTemporaryPath("mend-\(MainFixtureFiles.uniqueName())")
        let directory = MainFixtureFiles.join(root, ".source")
        #expect(MainFixtureFiles.makeDirectory(MainFixtureFiles.join(root, "Sources")))
        #expect(MainFixtureFiles.makeDirectory(directory))
        func write(_ text: Swift.String, _ path: Swift.String) {
            #expect(MainFixtureFiles.makeDirectory(MainFixtureFiles.parent(of: path)))
            #expect(MainFixtureFiles.createFile(path, contents: Swift.Array(text.utf8)))
        }
        write("// swift-tools-version: 6.4\n", MainFixtureFiles.join(root, "Package.swift"))
        write("# Example\n", MainFixtureFiles.join(root, "README.md"))
        for (path, text) in files { write(text, MainFixtureFiles.join(root, path)) }
        paths = (["Package.swift", "README.md"] + files.keys).sorted()
        subject = try Rule.Source.Workspace.subject(
            identity: "rule-codes/example@\(Swift.String(repeating: "a", count: 40))",
            root: root,
            paths: paths
        )
        let policy = Rule.Source.Policy.current
        write(policy.swiftFormat.contents, MainFixtureFiles.join(directory, ".swift-format"))
        write(policy.swiftFormatRepair.contents, MainFixtureFiles.join(directory, ".swift-format-repair"))
        write(policy.swiftLint.contents, MainFixtureFiles.join(directory, ".swiftlint.yml"))
        func tool(_ name: Swift.String) throws(Rule.Error) -> (path: Swift.String, digest: Source.Profile.Digest) {
            let path = MainFixtureFiles.join(directory, name)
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
            swiftFormatExecutable: format.path,
            swiftFormatTool: format.digest,
            swiftLintExecutable: swiftLint.path,
            swiftLint: .init(origin: .local, digest: swiftLint.digest),
            linterExecutable: linter.path,
            linter: .init(origin: .local, digest: linter.digest),
            directory: prepared,
            profiles: [:],
            verifiedProfiles: []
        )
    }

    func text(_ path: Swift.String) -> Swift.String? {
        MainFixtureFiles.readBytesIfPresent(MainFixtureFiles.join(root, path)).map {
            Swift.String(decoding: $0, as: Swift.UTF8.self)
        }
    }

    func remove() { MainFixtureFiles.discard(root) }

    func mend(rounds: Swift.Int = 24) async throws(Rule.Error) -> Rule.Source.Repaired {
        try await Rule.Source.Application(process: process).mend(
            subject: subject,
            bundle: .primitives,
            paths: paths,
            preparation: preparation,
            rounds: rounds
        )
    }

    var process: Source.Engine.Process {
        .init { [self] executable, arguments, directory, _ in
            if executable == preparation.swiftLintExecutable {
                guard arguments.contains("--fix") else {
                    return .init(status: 64, output: "", diagnostics: "unexpected command")
                }
                runs.corrected.withLock { rules in
                    for (index, argument) in arguments.enumerated() where argument == "--only-rule" {
                        rules.append(arguments[index + 1])
                    }
                }
                for file in arguments where file.hasSuffix(".swift") {
                    guard let bytes = MainFixtureFiles.readBytesIfPresent(file) else { continue }
                    let text = Swift.String(decoding: bytes, as: Swift.UTF8.self)
                    guard text.contains("LOOSE") else { continue }
                    let fixed = MainFixtureFiles.replacingAll("LOOSE", with: "TIGHT", in: text)
                    #expect(MainFixtureFiles.createFile(file, contents: Swift.Array(fixed.utf8)))
                }
                return .init(status: 0, output: "", diagnostics: "")
            }
            guard executable == preparation.linterExecutable else {
                return .init(status: 64, output: "", diagnostics: "unexpected tool")
            }
            runs.count.withLock { $0 += 1 }
            return .init(status: 0, output: Self.report(of: directory), diagnostics: "")
        }
    }

    private static func sources(under root: Swift.String, _ relative: Swift.String = "") -> [Swift.String] {
        let directory = relative.isEmpty ? root : MainFixtureFiles.join(root, relative)
        var found: [Swift.String] = []
        let names: [Swift.String]
        do { names = try MainFixtureFiles.contents(ofDirectory: directory) } catch { names = [] }
        for name in names {
            let path = relative.isEmpty ? name : relative + "/" + name
            if MainFixtureFiles.isDirectory(MainFixtureFiles.join(root, path)) {
                found += sources(under: root, path)
            } else if name.hasSuffix(".swift") {
                found.append(path)
            }
        }
        return found
    }

    private static func quoted(_ text: Swift.String) -> Swift.String {
        var result = "\""
        for character in text {
            switch character {
            case "\"": result += "\\\""
            case "\\": result += "\\\\"
            case "\n": result += "\\n"
            default: result.append(character)
            }
        }
        return result + "\""
    }

    /// The runner's structured report of the package at `root`.
    private static func report(of root: Swift.String) -> Swift.String {
        let rules = Rule.Source.Profile(policy: .current).rules(for: .primitives).map(\.token)
        let first = rules[0]
        let second = rules[1]
        let relative = sources(under: root).sorted().filter { path in
            let bytes = MainFixtureFiles.readBytesIfPresent(root + "/" + path) ?? []
            return !Swift.String(decoding: bytes, as: Swift.UTF8.self).hasPrefix("// swift-format-ignore-file")
        }
        var findings: [Swift.String] = []
        var suppressions: [Swift.String] = []
        var proposals: [Swift.String] = []
        func finding(_ rule: Swift.String, _ file: Swift.String) -> Swift.String {
            "{\"rule\":\(quoted(rule)),\"severity\":\"warning\",\"message\":\"found\",\"fileID\":\(quoted(file)),"
                + "\"filePath\":\(quoted(file)),\"line\":1,\"column\":1}"
        }
        func proposal(_ rule: Swift.String, _ file: Swift.String, _ edits: [Swift.String]) -> Swift.String {
            "{\"file\":\(quoted(file)),\"rule\":\(quoted(rule)),\"proposal\":"
                + (edits.isEmpty
                    ? "{\"status\":\"unchanged\"}"
                    : "{\"status\":\"edits\",\"edits\":[\(edits.joined(separator: ","))]}") + "}"
        }
        for path in relative {
            let file = root + "/" + path
            let text = Swift.String(
                decoding: MainFixtureFiles.readBytesIfPresent(file) ?? [],
                as: Swift.UTF8.self
            )
            let lines = MainFixtureFiles.components(of: text, separatedBy: "\n")
            let marked = lines.filter { $0.contains("BAD") || $0.contains("STUCK") || $0.contains("TRADE") }
            if lines.contains("OTHER") {
                findings.append(finding(second, file))
                proposals.append(proposal(second, file, []))
            }
            if !marked.isEmpty {
                for line in marked {
                    if line.contains("EXCUSED") {
                        suppressions.append(finding(first, file))
                    } else {
                        findings.append(finding(first, file))
                    }
                }
                let fixed = MainFixtureFiles.replacingAll(
                    "STUCK",
                    with: "STUCK ",
                    in: MainFixtureFiles.replacingAll(
                        "TRADE",
                        with: "OTHER",
                        in: MainFixtureFiles.replacingAll("BAD", with: "GOOD", in: text)
                    )
                )
                proposals.append(
                    proposal(first, file, ["{\"operation\":\"rewrite\",\"path\":\(quoted(path)),\"contents\":\(quoted(fixed))}"])
                )
            }
            let folder = path.split(separator: "/").dropLast().joined(separator: "/")
            if lines.contains("TWO") {
                findings.append(finding(second, file))
                let kept = lines.filter { $0 != "TWO" }.joined(separator: "\n")
                proposals.append(
                    proposal(
                        second,
                        file,
                        [
                            "{\"operation\":\"rewrite\",\"path\":\(quoted(path)),\"contents\":\(quoted(kept))}",
                            "{\"operation\":\"create\",\"path\":\(quoted(folder + "/Second.swift")),"
                                + "\"contents\":\"let second = 2\\n\"}",
                        ]
                    )
                )
            } else if path.hasSuffix("/Wrong.swift") {
                findings.append(finding(second, file))
                proposals.append(
                    proposal(
                        second,
                        file,
                        ["{\"operation\":\"move\",\"from\":\(quoted(path)),\"to\":\(quoted(folder + "/Right.swift"))}"]
                    )
                )
            }
        }
        let files = relative.map { root + "/" + $0 }
        var observations: [Swift.String] = []
        for file in files {
            for rule in rules {
                observations.append(
                    "{\"file\":\(quoted(file)),\"rule\":\(quoted(rule)),\"applicable\":true,"
                        + "\"coverage\":{\"status\":\"measured\"}}"
                )
            }
        }
        let controls = rules.map {
            "{\"identity\":\(quoted("control of " + $0)),\"rule\":\(quoted($0)),\"expectation\":{\"status\":\"clean\"},"
                + "\"actualFindings\":0,\"coverage\":{\"status\":\"measured\"}}"
        }
        let names = rules.map(quoted).joined(separator: ",")
        return "{\"schema\":2,\"files\":[\(files.map(quoted).joined(separator: ","))],"
            + "\"activeRules\":[\(names)],\"applicableRules\":[\(files.isEmpty ? "" : names)],"
            + "\"observations\":[\(observations.joined(separator: ","))],"
            + "\"findings\":[\(findings.joined(separator: ","))],"
            + "\"suppressions\":[\(suppressions.joined(separator: ","))],"
            + "\"repairProposals\":[\(proposals.joined(separator: ","))],"
            + "\"controls\":[\(controls.joined(separator: ","))],"
            + "\"summary\":{\"files\":\(files.count),\"activeRules\":\(rules.count),"
            + "\"applicableRules\":\(files.isEmpty ? 0 : rules.count),"
            + "\"applicableObservations\":\(observations.count),\"measuredObservations\":\(observations.count),"
            + "\"unmeasuredObservations\":0,\"findings\":\(findings.count),\"suppressions\":\(suppressions.count),"
            + "\"repairProposals\":\(proposals.count),\"controls\":\(controls.count),\"failedControls\":0,"
            + "\"unmeasuredControls\":0}}"
    }
}

@Test
func `mend applies a rewrite, a rename and a split, and SwiftLint's correction, in one pass over the package`() async throws {
    let package = try Mended(files: [
        "Sources/A.swift": "let a = \"BAD\"\n",
        "Sources/Wrong.swift": "let right = 1\n",
        "Sources/First.swift": "let first = 1\nTWO\n",
        "Sources/L.swift": "let l = \"LOOSE\"\n",
        "Sources/Clean.swift": "let clean = 1\n",
    ])

    let repaired = try await package.mend()

    #expect(repaired.rewritten == ["Sources/A.swift", "Sources/First.swift", "Sources/L.swift"])
    #expect(repaired.created == ["Sources/Second.swift"])
    #expect(repaired.moved == [.init(from: "Sources/Wrong.swift", to: "Sources/Right.swift")])
    #expect(repaired.deleted.isEmpty)
    #expect(repaired.declined.isEmpty)
    #expect(repaired.changed)
    #expect(package.text("Sources/A.swift") == "let a = \"GOOD\"\n")
    #expect(package.text("Sources/Wrong.swift") == nil)
    #expect(package.text("Sources/Right.swift") == "let right = 1\n")
    #expect(package.text("Sources/First.swift") == "let first = 1\n")
    #expect(package.text("Sources/Second.swift") == "let second = 2\n")
    #expect(package.text("Sources/L.swift") == "let l = \"TIGHT\"\n")
    #expect(package.text("Sources/Clean.swift") == "let clean = 1\n")
    #expect(package.text("README.md") == "# Example\n")
    #expect(!MainFixtureFiles.exists(MainFixtureFiles.join(package.root, ".source/repair")))
    package.remove()
}

@Test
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

@Test
func `mend gives a file the repairs of two rules in two rounds`() async throws {
    let package = try Mended(files: ["Sources/Both.swift": "let both = \"BAD\"\nTWO\n"])

    let repaired = try await package.mend()

    #expect(repaired.rewritten == ["Sources/Both.swift"])
    #expect(repaired.created == ["Sources/Second.swift"])
    #expect(package.text("Sources/Both.swift") == "let both = \"GOOD\"\n")
    #expect(package.runs.count.withLock { $0 } == 3)
    package.remove()
}

@Test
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

@Test
func `mend takes back a repair that puts another rule's finding in the place of its own`() async throws {
    let package = try Mended(files: ["Sources/T.swift": "TRADE\n"])

    let repaired = try await package.mend()

    #expect(!repaired.changed)
    #expect(repaired.declined.map(\.file) == ["Sources/T.swift"])
    #expect(repaired.declined.first?.reason.contains("a finding of another rule") == true)
    #expect(package.text("Sources/T.swift") == "TRADE\n")
    package.remove()
}

@Test
func `mend leaves a rule's findings in a file where one of them is suppressed`() async throws {
    let package = try Mended(files: ["Sources/E.swift": "let e = \"BAD\"\nlet f = \"BAD\" // EXCUSED\n"])

    let repaired = try await package.mend()

    #expect(!repaired.changed)
    #expect(repaired.declined.map(\.file) == ["Sources/E.swift"])
    #expect(repaired.declined.first?.reason.contains("suppressed") == true)
    #expect(package.text("Sources/E.swift") == "let e = \"BAD\"\nlet f = \"BAD\" // EXCUSED\n")
    package.remove()
}

@Test
func `mend of a package with nothing to repair changes nothing and measures once`() async throws {
    let package = try Mended(files: ["Sources/Clean.swift": "let clean = 1\n"])

    let repaired = try await package.mend()

    #expect(repaired == .init(rewritten: [], declined: []))
    #expect(package.runs.count.withLock { $0 } == 1)
    #expect(package.text("Sources/Clean.swift") == "let clean = 1\n")
    package.remove()
}

@Test
func `mend stops after its rounds and applies what it has`() async throws {
    let package = try Mended(files: ["Sources/Both.swift": "let both = \"BAD\"\nTWO\n"])

    let repaired = try await package.mend(rounds: 1)

    #expect(repaired.rewritten == ["Sources/Both.swift"])
    #expect(repaired.created.isEmpty)
    #expect(package.text("Sources/Both.swift") == "let both = \"GOOD\"\nTWO\n")
    package.remove()
}

@Test
func `mend refuses a preparation made for another subject`() async throws {
    let package = try Mended(files: ["Sources/A.swift": "let a = \"BAD\"\n"])
    let other = try Mended(files: ["Sources/A.swift": "let a = \"BAD\"\n", "Sources/B.swift": "let b = 1\n"])

    await #expect(throws: Rule.Error.self) {
        _ = try await Rule.Source.Application(process: package.process).mend(
            subject: package.subject,
            bundle: .primitives,
            paths: package.paths,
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
        _ edits: [Source.Repair.Evidence.Edit]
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

@Test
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

@Test
func `mend asks SwiftLint to correct the policy's rules but syntactic_sugar, which can name another type`() async throws {
    let package = try Mended(files: ["Sources/L.swift": "let l = \"LOOSE\"\n"])

    _ = try await package.mend()

    let corrected = package.runs.corrected.withLock { $0 }
    #expect(corrected.contains("duplicate_imports"))
    #expect(corrected.contains("vertical_whitespace_between_cases"))
    #expect(!corrected.contains("syntactic_sugar"))
    #expect(Rule.Source.Policy.current.swiftLintRules.map(\.token).contains("syntactic_sugar"))
    #expect(Rule.Source.Application.uncorrected == ["syntactic_sugar"])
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
