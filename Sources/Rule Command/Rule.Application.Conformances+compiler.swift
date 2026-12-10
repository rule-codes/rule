import File_System
import Rule
import Rule_Conformance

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
        Rule.Application.Sweep.remove("\(probe)/Package.resolved")
        try Rule.Application.Rename.write(Self.manifest(dependency: dependency, products: products), to: Rule.Application.Compose.path("\(probe)/Package.swift"))
        var answers: [Rule::Rule.Conformance.Question: Rule::Rule.Conformance.Answer] = [:]
        var remaining = questions
        for _ in 0..<8 {
            let source = Rule::Rule.Conformance.Probe(imports: modules, questions: remaining)
            try Rule.Application.Rename.write(source.text, to: Rule.Application.Compose.path("\(directory)/Probe.swift"))
            let build = try await Rule.Application.Sweep.Lint.run(["swift", "build", "--package-path", probe])
            let diagnostics = Rule::Rule.Conformance.Diagnostic.all(in: build.out + "\n" + build.err)
            var placed: [Rule::Rule.Conformance.Question: [Rule::Rule.Conformance.Diagnostic]] = [:]
            for diagnostic in diagnostics where diagnostic.file.hasSuffix("ConformanceProbe/Probe.swift") {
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
                return (answers, errors.isEmpty ? [.init(file: dependency, line: 0, error: true, message: Self.tail(build.err + build.out))] : errors)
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
        var originals: [Swift.String: Swift.String] = [:]
        for file in Swift.Set(additions.map(\.subject.file)) {
            originals[file] = try Rule.Application.Rename.text(at: Rule.Application.Compose.path("\(copy)/\(file)"))
        }
        var failed: [Rule::Rule.Conformance.Addition: Swift.String] = [:]
        var remaining = additions
        for _ in 0..<12 {
            guard !remaining.isEmpty else { return failed }
            var placed: [Swift.String: [Swift.Int: Rule::Rule.Conformance.Addition]] = [:]
            for (file, original) in originals {
                let written = Rule::Rule.Conformance.Addition.appended(remaining.filter { $0.subject.file == file }, to: original)
                placed[file] = written.lines
                try Rule.Application.Rename.write(written.text, to: Rule.Application.Compose.path("\(copy)/\(file)"))
            }
            let build = try await Rule.Application.Sweep.Lint.run(["swift", "build", "--package-path", copy])
            var attributed = false
            var unattributed: [Rule::Rule.Conformance.Diagnostic] = []
            for diagnostic in Rule::Rule.Conformance.Diagnostic.all(in: build.out + "\n" + build.err) {
                guard diagnostic.error || diagnostic.sendableSubject != nil else { continue }
                let file = originals.keys.first { diagnostic.file.hasSuffix("/\($0)") }
                var culprit = file.flatMap { placed[$0]?[diagnostic.line] }
                if culprit == nil, let file, let name = diagnostic.sendableSubject {
                    culprit = remaining.first { $0.subject.file == file && $0.conformance == .sendable && $0.subject.simple == name }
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
                guard let file = originals.keys.first(where: { diagnostic.file.hasSuffix("/\($0)") }) else { continue }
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
        files: [Swift.String],
        products: [Swift.String],
        modules: [Swift.String],
        probe: Swift.String
    ) async throws(Rule::Rule.Error) -> Swift.Set<Rule::Rule.Conformance.Question> {
        var originals: [Swift.String: Swift.String] = [:]
        for file in files {
            originals[file] = try Rule.Application.Rename.text(at: Rule.Application.Compose.path("\(copy)/\(file)"))
        }
        var keys = Swift.Set(candidates.map(\.subject.key))
        for _ in 0..<8 {
            guard !keys.isEmpty else { return [] }
            for (file, original) in originals {
                try Rule.Application.Rename.write(
                    Rule::Rule.Conformance.removingSendable(from: original, keys: keys),
                    to: Rule.Application.Compose.path("\(copy)/\(file)")
                )
            }
            let asked = candidates.filter { keys.contains($0.subject.key) }
            let result = try await Self.asked(asked, dependency: copy, products: products, modules: modules, probe: probe)
            guard let failure = result.failure else {
                return Swift.Set(asked.filter { result.answers[$0] == .holds })
            }
            var restored: Swift.Set<Swift.String> = []
            for diagnostic in failure {
                for question in asked
                where diagnostic.message.contains("'\(question.subject.simple)'") || diagnostic.file.hasSuffix("/\(question.subject.file)") {
                    restored.insert(question.subject.key)
                }
            }
            guard !restored.isEmpty else { return [] }
            keys.subtract(restored)
        }
        return []
    }

    static func manifest(dependency: Swift.String, products: [Swift.String]) -> Swift.String {
        let identity = dependency.split(separator: "/").last.map(Swift.String.init) ?? dependency
        let named = Swift.Array(Swift.Set(products)).sorted().map { "                .product(name: \"\($0)\", package: \"\(identity)\")," }
        return """
            // swift-tools-version: 6.4

            import PackageDescription

            let package = Package(
                name: "conformance-probe",
                platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)],
                dependencies: [
                    .package(path: "\(dependency)"),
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

    static func copy(_ root: Swift.String, to destination: Swift.String, build: Swift.String) async throws(Rule::Rule.Error) {
        func quoted(_ text: Swift.String) -> Swift.String { "'" + text.replacing("'", with: "'\\''") + "'" }
        let excluded = build.split(separator: "/").last.map(Swift.String.init) ?? ".build"
        let script =
            "rm -rf \(quoted(destination)) && mkdir -p \(quoted(destination)) && tar -C \(quoted(root)) --exclude .build --exclude .git "
            + "--exclude \(quoted(excluded)) -cf - . | tar -C \(quoted(destination)) -xf -"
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
