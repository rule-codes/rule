#if Command
    package import Command
    import Console
    import File_System
    import Git
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Conformance
    import Rule_Counted

    extension Rule.Application {
        package struct Conformances: Sendable, Command::Command.`Protocol` {
            package var build: Swift.String
            package var json: Swift.Bool
            package var write: Swift.Bool

            package init(build: Swift.String = ".build", json: Swift.Bool = false, write: Swift.Bool = false) {
                self.build = build
                self.json = json
                self.write = write
            }
        }
    }

    extension Rule.Application.Conformances {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "conformances",
                abstract: "Say which of Sendable, Equatable and Hashable hold for the package's public value types.",
                discussion: """
                    Run it in a package directory (rule-codes/Issues#134). It reads the package structs and enums of \
                    each library target, an enum without a case left out, and asks the compiler from a scratch package \
                    under <build>/conformances, which names this one by its path, whether each type conforms to \
                    Sendable, Equatable and Hashable, inferred conformances included; each generic parameter is given \
                    Int, one constrained to AnyObject a class that is Sendable and Hashable, and one constrained to a \
                    class of the target that class. A question that cannot be asked of a type with such a parameter is \
                    not judged, and the package is then not green. A type with a stored weak or unowned property is not asked \
                    Equatable or Hashable: a weak reference turns nil, so its hash would change, and an unowned one traps \
                    once its object is gone. Nor is a type with a deinit: \
                    it is a unique handle, and equality of what it stores does not fit it. A conformance that holds is declared when the type's declaration or an extension in the \
                    target names it (Hashable declares Equatable), and inferred otherwise. For each that does not \
                    hold, a scratch copy of the package adds it, conditional on every generic parameter in scope, at \
                    the end of the file that declares the type, and is built: when it builds, the finding is \
                    \"possible and missing\". For each type that writes Sendable without a condition, a second copy \
                    takes that out and the compiler is asked again: when the type is still Sendable, the finding is \
                    \"declared and inferred\". A Sendable written under another `#if`, such as a trait's, has a condition \
                    and is not asked: the trait's code may need it. A type under `#if os(...)` or `#if canImport(...)` whose condition does \
                    not hold here is absent and not asked. Nothing is written into this package. It prints, per \
                    target, each finding and each conformance that could not be asked, and a last line with the \
                    state: green when there is no finding, red when there is one, empty when the libraries have no \
                    package struct or enum with a value. --json prints instead one JSON object per type and \
                    conformance (target, type, conformance, state declared, inferred, missing, absent or unknown, \
                    frozen, generic, finding, message) and last the package's state with its totals. --write writes each finding into this \
                    package: it takes each declared Sendable the compiler infers out of the declaration and its \
                    extensions, and appends each missing conformance that built in the copy to the file of the type's \
                    declaration, as the copy did. A change is kept only when the package then builds and its tests pass \
                    (it builds, when it has no tests): all changes are tried at once, and when that fails, by halves down \
                    to each conformance, which is left out with the reason. When the package does not pass before the \
                    change, nothing is written. A conformance that could not be asked is left alone. It prints each \
                    change, written or not written with its reason; --json gives each finding's line a field written, \
                    and unwritten with the reason. The exit status is 0 when green or empty, 1 when red, and 2 when it \
                    could not run; with --write, red means a finding was not written.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.build,
                    name: .long(.literal("build")),
                    placeholder: "directory",
                    help: .init(abstract: "The build directory (default: .build).")
                )
                Command::Command.Flag(
                    \.json,
                    name: .long(.literal("json")),
                    help: .init(abstract: "Print one JSON object per type and conformance, and for the package.")
                )
                Command::Command.Flag(
                    \.write,
                    name: .long(.literal("write")),
                    help: .init(abstract: "Write each finding into the package where it then builds and its tests pass.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                code = try await checked()
            } catch {
                Console.Output.error("rule codes conformances: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }

        private func checked() async throws(Rule::Rule.Error) -> Swift.Int32 {
            let root = try Self.absolute(".")
            let manifest = Rule::Rule.Counted.Manifest(
                try Rule.Application.Rename.text(at: Rule.Application.Compose.path("Package.swift"))
            )
            guard let package = manifest.name else { throw .configuration("Package.swift names no package") }
            var targets: [Target] = []
            for library in manifest.libraries {
                var reading = Rule::Rule.Conformance.Reading()
                let prefix = "\(root)/"
                var files: [File.Path] = []
                for file in try Rule.Application.Allocations.swiftFiles(under: library.path.description) {
                    let relative = file.hasPrefix(prefix) ? Swift.String(file.dropFirst(prefix.count)) : file
                    let path = try Rule.Application.Compose.path(relative)
                    files.append(path)
                    let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))
                    reading.merge(Rule::Rule.Conformance.Reading(text, file: path))
                }
                targets.append(.init(library: library, reading: reading, files: files))
            }
            var answers: [Rule::Rule.Conformance.Question: Rule::Rule.Conformance.Answer] = [:]
            var questions: [Rule::Rule.Conformance.Question] = []
            var unasked: [(target: Swift.String, subject: Rule::Rule.Conformance.Subject)] = []
            var owners: [Rule::Rule.Conformance.Question: Target] = [:]
            for target in targets {
                for subject in target.reading.resolved {
                    guard let type = target.reading.expression(of: subject, module: target.module) else {
                        unasked.append((target.library.target, subject))
                        continue
                    }
                    for name in Rule::Rule.Conformance.Name.allCases where subject.asks(name) {
                        let question = Rule::Rule.Conformance.Question(subject: subject, conformance: name, type: type)
                        questions.append(question)
                        owners[question] = target
                    }
                }
            }
            guard !questions.isEmpty || !unasked.isEmpty else {
                if json {
                    print(JSON.object([("package", .string(package)), ("state", .string("empty")), ("types", .number(0))]).serialize())
                } else {
                    print("empty: \(package) has no public struct or enum with a value")
                }
                return 0
            }
            try Rule.Application.Allocations.create("\(build)/conformances")
            let scratch = try Self.absolute("\(build)/conformances")
            let products = targets.map { "\($0.library.product)" }
            let modules = targets.map(\.module)
            answers = try await Self.ask(questions, dependency: root, products: products, modules: modules, probe: "\(scratch)/probe")

            let missing = questions.filter { answers[$0] == .missing }
            var possible: Swift.Set<Rule::Rule.Conformance.Question> = []
            var impossible: [Rule::Rule.Conformance.Question: Swift.String] = [:]
            var added: [Rule::Rule.Conformance.Question: Rule::Rule.Conformance.Addition] = [:]
            if !missing.isEmpty {
                let copy = "\(scratch)/added/\(package)"
                try await Self.copy(root, to: copy, build: build)
                let additions = missing.compactMap { question -> (Rule::Rule.Conformance.Question, Rule::Rule.Conformance.Addition)? in
                    guard let parameters = owners[question]?.reading.parameters(of: question.subject)
                    else { return nil }
                    return (question, .init(subject: question.subject, conformance: question.conformance, parameters: parameters))
                }
                let failed = try await Self.add(additions.map(\.1), copy: copy)
                for (question, addition) in additions {
                    if let message = failed[addition] { impossible[question] = message } else { possible.insert(question) }
                    added[question] = addition
                }
            }

            let candidates = questions.filter { $0.conformance == .sendable && $0.subject.sendableWritten && answers[$0] == .holds }
            var inferred: Swift.Set<Rule::Rule.Conformance.Question> = []
            if !candidates.isEmpty {
                let copy = "\(scratch)/removed/\(package)"
                try await Self.copy(root, to: copy, build: build)
                inferred = try await Self.removed(
                    candidates,
                    copy: copy,
                    files: targets.flatMap(\.files),
                    products: products,
                    modules: modules,
                    probe: "\(scratch)/probe-removed"
                )
            }

            var unwritten: [Rule::Rule.Conformance.Question: Swift.String] = [:]
            if write {
                let changes =
                    questions.filter(inferred.contains).map(Rule::Rule.Conformance.Change.removal)
                    + questions.filter(possible.contains).compactMap { added[$0].map(Rule::Rule.Conformance.Change.addition) }
                if !changes.isEmpty {
                    let refused = try await Self.written(changes, root: root, files: targets.flatMap(\.files))
                    var asked: [Rule::Rule.Conformance.Subject: [Rule::Rule.Conformance.Name: Rule::Rule.Conformance.Question]] = [:]
                    for question in questions { asked[question.subject, default: [:]][question.conformance] = question }
                    for change in changes {
                        guard let question = asked[change.subject]?[change.conformance] else { continue }
                        if let why = refused[change] { unwritten[question] = why }
                        if !json {
                            let state = refused[change] == nil ? "written" : "not written"
                            let why = refused[change].map { "\t\($0)" } ?? ""
                            print("\(state)\t\(change.spelled)\t\(change.subject.name)\t\(change.conformance.spelled)\(why)")
                        }
                    }
                }
            }

            var findings = 0
            var unjudged = 0
            var unknown = 0
            var absent = 0
            for target in targets {
                let own = questions.filter { owners[$0]?.library.target == target.library.target }
                var lines: [Swift.String] = []
                for question in own {
                    let answer = answers[question] ?? .unknown("not answered")
                    var state = answer.spelled
                    var message: Swift.String?
                    var finding: Swift.String?
                    switch answer {
                    case .holds:
                        state = question.subject.declares(question.conformance) ? "declared" : "inferred"
                        if inferred.contains(question) { finding = "declared and inferred" }

                    case .missing:
                        if possible.contains(question) { finding = "possible and missing" }
                        message = impossible[question]

                    case .absent:
                        absent += 1

                    case .unknown(let why):
                        unknown += 1
                        message = why
                    }
                    if finding != nil { findings += 1 }
                    let blind = answer.spelled == "unknown" && target.reading.classed(question.subject)
                    if blind { unjudged += 1 }
                    if json {
                        var fields: [(Swift.String, JSON)] = [
                            ("target", .string(target.library.target)), ("type", .string(question.subject.name)),
                            ("conformance", .string(question.conformance.spelled)), ("state", .string(state)),
                            ("frozen", .bool(question.subject.frozen)), ("generic", .bool(question.subject.parameters != [])),
                        ]
                        if let finding { fields.append(("finding", .string(finding))) }
                        if write, finding != nil {
                            fields.append(("written", .bool(unwritten[question] == nil)))
                            if let why = unwritten[question] { fields.append(("unwritten", .string(why))) }
                        }
                        if let message { fields.append(("message", .string(message))) }
                        print(JSON.object(fields).serialize())
                    } else if let finding {
                        lines.append("    \(finding)\t\(question.subject.name)\t\(question.conformance.spelled)")
                    } else if case .unknown(let why) = answer {
                        lines.append("    \(blind ? "not judged" : "unknown")\t\(question.subject.name)\t\(question.conformance.spelled)\t\(why)")
                    }
                }
                for entry in unasked where entry.target == target.library.target {
                    unknown += 1
                    let why = "a type on its path has a value generic or a pack"
                    if json {
                        print(
                            JSON.object([
                                ("target", .string(entry.target)), ("type", .string(entry.subject.name)), ("state", .string("unknown")),
                                ("message", .string(why)),
                            ]).serialize()
                        )
                    } else {
                        lines.append("    unknown\t\(entry.subject.name)\t\(why)")
                    }
                }
                if !json {
                    let types = Swift.Set(own.map(\.subject.name)).count
                    print("\(target.library.target): \(types) public structs and enums with a value")
                    for line in lines { print(line) }
                }
            }
            let types = Swift.Set(questions.map(\.subject.name)).count + unasked.count
            let left = write ? unwritten.count : findings
            let state = left > 0 || unjudged > 0 ? "red" : "green"
            let missed = possible.count
            let redundant = inferred.count
            if json {
                var fields: [(Swift.String, JSON)] = [
                    ("package", .string(package)), ("state", .string(state)), ("types", .number(types)),
                    ("possible and missing", .number(missed)), ("declared and inferred", .number(redundant)),
                    ("unknown", .number(unknown)), ("not judged", .number(unjudged)), ("absent", .number(absent)),
                ]
                if write { fields += [("written", .number(findings - unwritten.count)), ("unwritten", .number(unwritten.count))] }
                print(JSON.object(fields).serialize())
            } else {
                let written = write ? "; \(findings - unwritten.count) written, \(unwritten.count) not written" : ""
                let asked = "\(unknown) not asked (\(unjudged) not judged behind a class constraint), \(absent) absent on this platform"
                print("\(state): \(types) types; \(missed) possible and missing, \(redundant) declared and inferred, \(asked)\(written)")
            }
            return state == "red" ? 1 : 0
        }
    }

    extension Rule.Application.Conformances {
        static func asked(
            _ questions: [Rule::Rule.Conformance.Question],
            dependency: Swift.String,
            products: [Swift.String],
            modules: [Swift.String],
            probe: Swift.String
        ) async throws(Rule::Rule.Error) -> (answers: [Rule::Rule.Conformance.Question: Rule::Rule.Conformance.Answer], failure: [Rule::Rule.Conformance.Diagnostic]?) {
            let directory = "\(probe)/Sources/ConformanceProbe"
            try Rule.Application.Allocations.create(directory)
            let mirrors = Rule.Application.Sweep.Pinned.file
            try Rule.Application.Allocations.mirror(from: "\(dependency)/\(mirrors)", to: "\(probe)/\(mirrors)")
            try Rule.Application.Allocations.mirror(
                from: "\(dependency)/\(Rule.Application.Sweep.Pinned.listed)",
                to: "\(probe)/\(Rule.Application.Sweep.Pinned.resolved)"
            )
            let traits = try await Self.traits(of: dependency)
            try Rule.Application.Rename.write(Self.manifest(dependency: dependency, products: products, traits: traits), to: Rule.Application.Compose.path("\(probe)/Package.swift"))
            var answers: [Rule::Rule.Conformance.Question: Rule::Rule.Conformance.Answer] = [:]
            var remaining = questions
            for _ in 0..<8 {
                let source = Rule::Rule.Conformance.Probe(imports: modules, questions: remaining)
                try Rule.Application.Rename.write(source.text, to: Rule.Application.Compose.path("\(directory)/Probe.swift"))
                let build = try await Rule.Application.Sweep.Lint.run(["swift", "build", "--package-path", probe])
                let diagnostics = Rule::Rule.Conformance.Diagnostic.all(in: build.out + "\n" + build.err)
                var placed: [Rule::Rule.Conformance.Question: [Rule::Rule.Conformance.Diagnostic]] = [:]
                for diagnostic in diagnostics where diagnostic.file.description.hasSuffix("ConformanceProbe/Probe.swift") {
                    if let question = source.lines[diagnostic.line] { placed[question, default: []].append(diagnostic) }
                }
                var refused = false
                for (question, found) in placed {
                    guard let answer = Rule::Rule.Conformance.Answer.reading(found, question: question) else { continue }
                    answers[question] = answer
                    if answer != .absent { refused = true }
                }
                remaining.removeAll { answers[$0] != nil }
                if build.code == 0 {
                    for question in remaining { answers[question] = .holds }
                    return (answers, nil)
                }
                guard refused else {
                    let errors = diagnostics.filter(\.error)
                    return (answers, errors.isEmpty ? [.init(file: try Rule.Application.Compose.path(dependency), line: 0, error: true, message: Self.tail(build.err + build.out))] : errors)
                }
            }
            throw .process("the probe did not settle in 8 builds")
        }

        static func ask(
            _ questions: [Rule::Rule.Conformance.Question],
            dependency: Swift.String,
            products: [Swift.String],
            modules: [Swift.String],
            probe: Swift.String
        ) async throws(Rule::Rule.Error) -> [Rule::Rule.Conformance.Question: Rule::Rule.Conformance.Answer] {
            let result = try await asked(questions, dependency: dependency, products: products, modules: modules, probe: probe)
            if let failure = result.failure {
                throw .process("the package does not build: " + failure.prefix(5).map { "\($0.file):\($0.line): \($0.message)" }.joined(separator: "; "))
            }
            return result.answers
        }

        static func add(_ additions: [Rule::Rule.Conformance.Addition], copy: Swift.String) async throws(Rule::Rule.Error) -> [Rule::Rule.Conformance.Addition: Swift.String] {
            var originals: [File.Path: Swift.String] = [:]
            for file in Swift.Set(additions.map(\.subject.file)) {
                originals[file] = try Rule.Application.Rename.text(at: Rule.Application.Compose.path("\(copy)/\(file)"))
            }
            var failed: [Rule::Rule.Conformance.Addition: Swift.String] = [:]
            var remaining = additions
            for _ in 0..<12 {
                guard !remaining.isEmpty else { return failed }
                var placed: [File.Path: [Swift.Int: Rule::Rule.Conformance.Addition]] = [:]
                var byFile: [File.Path: [Rule::Rule.Conformance.Addition]] = [:]
                var sendables: [Swift.String: [Rule::Rule.Conformance.Addition]] = [:]
                for addition in remaining {
                    byFile[addition.subject.file, default: []].append(addition)
                    if addition.conformance == .sendable {
                        sendables["\(addition.subject.file)\u{0}\(addition.subject.simple)", default: []].append(addition)
                    }
                }
                for (file, original) in originals {
                    let written = Rule::Rule.Conformance.Addition.appended(byFile[file] ?? [], to: original)
                    placed[file] = written.lines
                    try Rule.Application.Rename.write(written.text, to: Rule.Application.Compose.path("\(copy)/\(file)"))
                }
                let build = try await Rule.Application.Sweep.Lint.run(["swift", "build", "--package-path", copy, "--enable-all-traits"])
                var attributed = false
                var unattributed: [Rule::Rule.Conformance.Diagnostic] = []
                for diagnostic in Rule::Rule.Conformance.Diagnostic.all(in: build.out + "\n" + build.err) {
                    guard diagnostic.error || diagnostic.sendableSubject != nil else { continue }
                    let file = originals.keys.first { diagnostic.file.description.hasSuffix("/\($0)") }
                    var culprit = file.flatMap { placed[$0]?[diagnostic.line] }
                    if culprit == nil, let file, let name = diagnostic.sendableSubject {
                        culprit = sendables["\(file)\u{0}\(name)"]?.first { failed[$0] == nil }
                    }
                    if let culprit, remaining.contains(culprit) {
                        failed[culprit] = diagnostic.message
                        remaining.removeAll { $0 == culprit }
                        attributed = true
                    } else if diagnostic.error {
                        unattributed.append(diagnostic)
                    }
                }
                if build.code == 0 { return failed }
                if attributed { continue }
                var blamed = false
                for diagnostic in unattributed {
                    guard let file = originals.keys.first(where: { diagnostic.file.description.hasSuffix("/\($0)") }) else { continue }
                    for addition in remaining where addition.subject.file == file {
                        failed[addition] = "the build failed in its file: \(diagnostic.message)"
                        blamed = true
                    }
                    remaining.removeAll { $0.subject.file == file }
                }
                if !blamed {
                    let why = unattributed.first.map { "\($0.file):\($0.line): \($0.message)" } ?? Self.tail(build.err + build.out)
                    for addition in remaining { failed[addition] = "the copy does not build: \(why)" }
                    return failed
                }
            }
            for addition in remaining { failed[addition] = "the copy did not settle in 12 builds" }
            return failed
        }

        static func removed(
            _ candidates: [Rule::Rule.Conformance.Question],
            copy: Swift.String,
            files: [File.Path],
            products: [Swift.String],
            modules: [Swift.String],
            probe: Swift.String
        ) async throws(Rule::Rule.Error) -> Swift.Set<Rule::Rule.Conformance.Question> {
            var originals: [File.Path: Swift.String] = [:]
            for file in files {
                originals[file] = try Rule.Application.Rename.text(at: Rule.Application.Compose.path("\(copy)/\(file)"))
            }
            var keys = Swift.Set(candidates.map(\.subject.key))
            var asked = candidates
            for _ in 0..<8 {
                guard !keys.isEmpty else { return [] }
                for (file, original) in originals {
                    try Rule.Application.Rename.write(
                        Rule::Rule.Conformance.text(removingSendableFrom: original, keys: keys),
                        to: Rule.Application.Compose.path("\(copy)/\(file)")
                    )
                }
                let result = try await Self.asked(asked, dependency: copy, products: products, modules: modules, probe: probe)
                guard let failure = result.failure else {
                    return Swift.Set(result.answers.filter { $0.value == .holds }.keys).intersection(asked)
                }
                var restored: Swift.Set<Swift.String> = []
                for diagnostic in failure {
                    for question in asked
                    where diagnostic.message.contains("'\(question.subject.simple)'") || diagnostic.file.description.hasSuffix("/\(question.subject.file)") {
                        restored.insert(question.subject.key)
                    }
                }
                guard !restored.isEmpty else { return [] }
                keys.subtract(restored)
                asked.removeAll { restored.contains($0.subject.key) }
            }
            return []
        }

        static func traits(of package: Swift.String) async throws(Rule::Rule.Error) -> [Swift.String] {
            let dump = try await Rule.Application.Sweep.Lint.run(["swift", "package", "--package-path", package, "dump-package"])
            guard dump.code == 0 else { throw .process("the manifest of \(package) does not evaluate: " + Self.tail(dump.err)) }
            return try Self.traits(dumped: dump.out)
        }

        static func traits(dumped text: Swift.String) throws(Rule::Rule.Error) -> [Swift.String] {
            do throws(JSON.Error) {
                return (try JSON.parse(text)["traits"].array ?? []).compactMap { Swift.String($0["name"] as JSON?) }.filter { $0 != "default" }.sorted()
            } catch {
                throw .configuration("the evaluated manifest is not JSON: \(error)")
            }
        }

        static func manifest(dependency: Swift.String, products: [Swift.String], traits: [Swift.String] = []) -> Swift.String {
            let identity = dependency.split(separator: "/").last.map(Swift.String.init) ?? dependency
            let enabled = traits.isEmpty ? "" : ", traits: [\(traits.map { "\"\($0)\"" }.joined(separator: ", "))]"
            let named = Swift.Array(Swift.Set(products)).sorted().map { "                .product(name: \"\($0)\", package: \"\(identity)\")," }
            return """
                // swift-tools-version: 6.4

                import PackageDescription

                let package = Package(
                    name: "conformance-probe",
                    platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)],
                    dependencies: [
                        .package(path: "\(dependency)"\(enabled)),
                    ],
                    targets: [
                        .target(
                            name: "ConformanceProbe",
                            dependencies: [
                \(named.joined(separator: "\n"))
                            ]
                        ),
                    ],
                    swiftLanguageModes: [.v6]
                )

                """
        }

        static func quoted(_ text: Swift.String) -> Swift.String { "'" + text.replacing("'", with: "'\\''") + "'" }

        static func copy(
            _ root: Swift.String,
            to destination: Swift.String,
            build: Swift.String,
            following links: Swift.Bool = false
        ) async throws(Rule::Rule.Error) {
            let excluded = build.split(separator: "/").last.map(Swift.String.init) ?? ".build"
            let script =
                "rm -rf \(quoted(destination)) && mkdir -p \(quoted(destination)) && tar -C \(quoted(root)) --exclude .build --exclude .git "
                + "--exclude \(quoted(excluded)) \(links ? "-h " : "")-cf - . | tar -C \(quoted(destination)) -xf -"
            let result = try await Rule.Application.Sweep.Lint.run(["sh", "-c", script])
            guard result.code == 0 else { throw .filesystem("cannot copy the package to \(destination): \(result.err)") }
        }

        static func absolute(_ path: Swift.String) throws(Rule::Rule.Error) -> Swift.String {
            let written = try Rule.Application.Compose.path(path)
            do throws(File.System.Canonical.Error) {
                return "\(try File.System.Canonical.resolve(written))"
            } catch {
                throw .filesystem("cannot resolve \(path): \(error)")
            }
        }

        static func tail(_ text: Swift.String) -> Swift.String {
            text.split(separator: "\n").suffix(5).joined(separator: " ")
        }
    }
#endif
