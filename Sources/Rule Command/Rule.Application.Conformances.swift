public import Command
import Console
import File_System
import JSON
import Process
public import Rule
import Rule_Conformance
import Rule_Counted

extension Rule.Application {
    public struct Conformances: Sendable, Command::Command.`Protocol` {
        public var build: Swift.String
        public var json: Swift.Bool

        public init(build: Swift.String = ".build", json: Swift.Bool = false) {
            self.build = build
            self.json = json
        }
    }
}

extension Rule.Application.Conformances {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "conformances",
            abstract: "Say which of Sendable, Equatable and Hashable hold for the package's public value types.",
            discussion: """
                Run it in a package directory (rule-codes/Issues#134). It reads the public structs and enums of \
                each library target, an enum without a case left out, and asks the compiler from a scratch package \
                under <build>/conformances, which names this one by its path, whether each type conforms to \
                Sendable, Equatable and Hashable, inferred conformances included; each generic parameter is given \
                Int. A conformance that holds is declared when the type's declaration or an extension in the \
                target names it (Hashable declares Equatable), and inferred otherwise. For each that does not \
                hold, a scratch copy of the package adds it, conditional on every generic parameter in scope, at \
                the end of the file that declares the type, and is built: when it builds, the finding is \
                \"possible and missing\". For each type that writes Sendable without a condition, a second copy \
                takes that out and the compiler is asked again: when the type is still Sendable, the finding is \
                \"declared and inferred\". A type under `#if os(...)` or `#if canImport(...)` whose condition does \
                not hold here is absent and not asked. Nothing is written into this package. It prints, per \
                target, each finding and each conformance that could not be asked, and a last line with the \
                state: green when there is no finding, red when there is one, excepted when the libraries have no \
                public struct or enum with a value. --json prints instead one JSON object per type and \
                conformance (target, type, conformance, state declared, inferred, missing, absent or unknown, \
                frozen, generic, finding, message) and last the package's state with its totals. The exit status \
                is 0 when green or excepted, 1 when red, and 2 when it could not run.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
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
        }
    }

    public mutating func run() async throws(Rule::Rule.Error) {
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
            var files: [Swift.String] = []
            for file in try Rule.Application.Allocations.swiftFiles(under: library.path) {
                let relative = file.hasPrefix(prefix) ? Swift.String(file.dropFirst(prefix.count)) : file
                files.append(relative)
                let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))
                reading.merge(Rule::Rule.Conformance.reading(text, file: relative))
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
                for name in Rule::Rule.Conformance.Name.allCases {
                    let question = Rule::Rule.Conformance.Question(subject: subject, conformance: name, type: type)
                    questions.append(question)
                    owners[question] = target
                }
            }
        }
        guard !questions.isEmpty || !unasked.isEmpty else {
            if json {
                print(JSON.object([("package", .string(package)), ("state", .string("excepted")), ("types", .number(0))]).serialize())
            } else {
                print("excepted: \(package) has no public struct or enum with a value")
            }
            return 0
        }
        try Rule.Application.Allocations.create("\(build)/conformances")
        let scratch = try Self.absolute("\(build)/conformances")
        let products = targets.map(\.library.product)
        let modules = targets.map(\.module)
        answers = try await Self.ask(questions, dependency: root, products: products, modules: modules, probe: "\(scratch)/probe")

        let missing = questions.filter { answers[$0] == .missing }
        var possible: Swift.Set<Rule::Rule.Conformance.Question> = []
        var impossible: [Rule::Rule.Conformance.Question: Swift.String] = [:]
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

        var findings = 0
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
                if json {
                    var fields: [(Swift.String, JSON)] = [
                        ("target", .string(target.library.target)), ("type", .string(question.subject.name)),
                        ("conformance", .string(question.conformance.spelled)), ("state", .string(state)),
                        ("frozen", .bool(question.subject.frozen)), ("generic", .bool(question.subject.parameters != [])),
                    ]
                    if let finding { fields.append(("finding", .string(finding))) }
                    if let message { fields.append(("message", .string(message))) }
                    print(JSON.object(fields).serialize())
                } else if let finding {
                    lines.append("    \(finding)\t\(question.subject.name)\t\(question.conformance.spelled)")
                } else if case .unknown(let why) = answer {
                    lines.append("    unknown\t\(question.subject.name)\t\(question.conformance.spelled)\t\(why)")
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
        let state = findings > 0 ? "red" : "green"
        let missed = possible.count
        let redundant = inferred.count
        if json {
            print(
                JSON.object([
                    ("package", .string(package)), ("state", .string(state)), ("types", .number(types)),
                    ("possible and missing", .number(missed)), ("declared and inferred", .number(redundant)),
                    ("unknown", .number(unknown)), ("absent", .number(absent)),
                ]).serialize()
            )
        } else {
            print("\(state): \(types) types; \(missed) possible and missing, \(redundant) declared and inferred, \(unknown) not asked, \(absent) absent on this platform")
        }
        return state == "red" ? 1 : 0
    }
}
