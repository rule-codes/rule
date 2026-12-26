#if Command
    import Async_Fanout
    import File_System
    import Package_Manager_Model
    import Process
    import Rule
    import Rule_Composition
    import Rule_Fork

    extension Rule.Application.Fork.Input {
        struct Side: Sendable {
            let program: Swift.String
            let kept: Swift.String
            let seed: Swift.Int
            let operations: [Swift.String]
            let causes: [Swift.String]
            let frameworks: [Swift.String]
            let end: Swift.ContinuousClock.Instant
        }
    }

    extension Rule.Application.Fork.Input.Side {
        typealias Answers = Rule::Rule.Fork.Input.Answers
        typealias Program = Rule::Rule.Fork.Input.Program

        static let part = 1_000

        static let environment = ["SWIFT_BACKTRACE=enable=no", "SWIFT_DETERMINISTIC_HASHING=1"]

        #if os(Linux)
            static let patch = "original-linux.patch"
        #elseif os(Windows)
            static let patch = "original-windows.patch"
        #else
            static let patch = "original-macos.patch"
        #endif

        static func adapt(_ original: Swift.String, with folder: Swift.String, until end: Swift.ContinuousClock.Instant) async throws(Rule::Rule.Error) -> Swift.Bool {
            guard let text = Rule.CI.Command.text(atPath: "\(folder)/\(Self.patch)") else { return false }
            let name = ".rule-\(Self.patch)"
            try Rule.Application.Compose.write(text, at: "\(original)/\(name)")
            defer { Rule.Application.Sweep.remove("\(original)/\(name)") }
            let applied = try await Rule.Application.Sweep.step(["git", "apply", name], in: original, until: end)
            guard applied.code == 0 else { throw .process("\(Self.patch) does not apply to the original: \(applied.err.prefix(400))") }
            return true
        }

        static func lay(_ package: Swift.String, with folder: Swift.String, into directory: Swift.String) async throws(Rule::Rule.Error) {
            let member = try Rule::Rule.Composition.Member(checkout: File.Directory(try Rule.Application.Compose.path(package)))
            let libraries = member.manifest.products.filter { product in
                if case .library = product.kind { return true }
                return false
            }
            let plain = Swift.Set(libraries.filter { $0.kind == .library(.automatic) }.map(\.targets))
            let products = libraries.filter { $0.kind == .library(.automatic) || !plain.contains($0.targets) }
            let identity = package.split(separator: "/").last.map(Swift.String.init) ?? package
            try await Rule.Application.Conformances.copy(folder, to: "\(directory)/Sources", build: ".build", following: true)
            for platform in ["linux", "macos", "windows"] { Rule.Application.Sweep.remove("\(directory)/Sources/original-\(platform).patch") }
            try Rule.Application.Compose.write(Program.source + "\n", at: "\(directory)/Sources/\(Program.support)")
            let defaults = member.manifest.traits.filter { "\($0.name)" == "default" }.flatMap { $0.enabledTraits.map { "\($0)" } }.sorted()
            let stated = Rule.CI.Command.text(atPath: "\(folder)/\(Rule::Rule.Fork.Input.traits)").map(Rule::Rule.Fork.Input.traits(stated:))
            Rule.Application.Sweep.remove("\(directory)/Sources/\(Rule::Rule.Fork.Input.traits)")
            let traits = stated ?? (defaults.isEmpty ? nil : defaults)
            try Rule.Application.Compose.write(
                Program.manifest(of: package, named: identity, products: products.map { "\($0.name)" }, traits: traits),
                at: "\(directory)/Package.swift"
            )
        }

        init(built directory: Swift.String, seed: Swift.Int, until end: Swift.ContinuousClock.Instant) async throws(Rule::Rule.Error) {
            let log = "\(directory)/build.log"
            let built = try await Rule.Application.Compose().swift(["build", "-c", "release"], in: File.Directory(try Rule.Application.Compose.path(directory)), log: log)
            guard case .exited(code: 0) = built.status else {
                throw .process("the program does not build: \(Rule::Rule.Composition.Log.failure(in: built.text) ?? "\(built.status)"); see \(log)")
            }
            let shown = try await Rule.Application.Sweep.step(["swift", "build", "-c", "release", "--show-bin-path"], in: directory, until: end)
            guard let line = shown.out.split(separator: "\n").first(where: { $0.hasPrefix("/") }) else {
                throw .process("swift build names no folder of products")
            }
            let program = "\(line)/\(Program.name)"
            let frameworks = try await Rule.Application.Fork.frameworks(until: end)
            let named = try await Rule.Application.Sweep.step(frameworks + [program, "--names"], until: end)
            let operations = Program.names("operation", in: named.out)
            guard !operations.isEmpty else {
                throw .process("the program names no operation and ended \(named.code): \((named.out + named.err).prefix(400))")
            }
            self.init(program: program, kept: "\(directory)/kept", seed: seed, operations: operations, causes: Program.names("cause", in: named.out), frameworks: frameworks, end: end)
        }

        func answers(from first: Swift.Int, count: Swift.Int) async -> Swift.Result<Answers, Rule::Rule.Error> {
            let parts = stride(from: first, to: first + count, by: Self.part).map { ($0, Swift.min($0 + Self.part, first + count)) }
            Rule.Application.Sweep.remove(kept)
            do throws(Rule::Rule.Error) { try Rule.Application.Compose.make(kept) } catch { return .failure(error) }
            return await merged(parts, of: count) { [kept] place, last in
                ["--from", "\(place)", "--count", "\(last - place)", "--keep", "\(kept)/\(last)"]
            }
        }

        func texts(of numbers: Swift.Set<Swift.Int>, from first: Swift.Int, count: Swift.Int) -> Answers {
            let lasts = Swift.Set(numbers.map { Swift.min(first + (($0 - first) / Self.part + 1) * Self.part, first + count) })
            var texts = Answers()
            for last in lasts.sorted() {
                let lines = (Rule.CI.Command.text(atPath: "\(kept)/\(last)") ?? "").split(separator: "\n")
                let asked = lines.filter { line in line.split(separator: "\t").first.flatMap { Swift.Int($0) }.map(numbers.contains) ?? false }
                _ = texts.take(asked.joined(separator: "\n"))
            }
            return texts
        }

        func answers(_ cases: [(number: Swift.Int, without: [Swift.Int])], showing: Swift.Bool = false) async -> Swift.Result<Answers, Rule::Rule.Error> {
            let sorted = cases.sorted { $0.number < $1.number }
            let parts = stride(from: 0, to: sorted.count, by: 200).map { Swift.Array(sorted[$0..<Swift.min($0 + 200, sorted.count)]) }
            let limits = parts.map { ($0.first?.number ?? 0, ($0.last?.number ?? 0) + 1) }
            return await merged(limits, of: sorted.count) { place, last in
                let left = sorted.filter { (place..<last).contains($0.number) }
                let named = left.map { "\($0.number):\($0.without.map(Swift.String.init).joined(separator: "."))" }
                return ["--cases", named.joined(separator: ",")] + (showing ? ["--show"] : [])
            }
        }

        private func merged(
            _ parts: [(Swift.Int, Swift.Int)],
            of count: Swift.Int,
            _ arguments: @escaping @Sendable (Swift.Int, Swift.Int) -> [Swift.String]
        ) async -> Swift.Result<Answers, Rule::Rule.Error> {
            let found = await Async.Fanout().map(parts) { part in
                await self.answers(part.0, part.1, arguments)
            }
            var all = Answers()
            for (answers, _) in found {
                all.cases.merge(answers.cases) { _, new in new }
                all.inputs.merge(answers.inputs) { _, new in new }
            }
            if let error = found.lazy.compactMap(\.error).first { return .failure(.process("\(error); \(program): \(all.progress(of: count))")) }
            return .success(all)
        }

        private func answers(
            _ first: Swift.Int,
            _ last: Swift.Int,
            _ arguments: @Sendable (Swift.Int, Swift.Int) -> [Swift.String]
        ) async -> (answers: Answers, error: Rule::Rule.Error?) {
            var answers = Answers()
            var place: Answers.Place = (first, 0)
            do throws(Rule::Rule.Error) {
                while place.number < last {
                    let asked = arguments(place.number, last)
                    guard asked != ["--cases", ""], asked != ["--cases", "", "--show"] else { break }
                    let ran = try await run(["--seed", "\(seed)", "--skip", "\(place.operation)"] + asked)
                    if answers.take(ran.out) { break }
                    guard left > 0 else { throw .process("the time was up") }
                    let reached = Self.reached(asked, after: answers, from: place, of: operations.count)
                    place = answers.end(at: reached, of: operations.count, "\(ran.code)")
                }
            } catch {
                return (answers, error)
            }
            return (answers, nil)
        }

        private var left: Swift.Int64 { (end - Swift.ContinuousClock.now).components.seconds }

        private func run(_ arguments: [Swift.String]) async throws(Rule::Rule.Error) -> (out: Swift.String, code: Swift.Int) {
            let left = left
            guard left > 0 else { throw .process("the time was up") }
            let output = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) -> Process.Output in
                do throws(Process.Error) {
                    return try Process.Spawn.run(
                        .init(
                            executable: "/usr/bin/env",
                            arguments: Self.environment + frameworks + [program] + arguments,
                            stdout: .pipe,
                            stderr: .pipe,
                            directory: nil,
                            timeout: .seconds(left)
                        )
                    )
                } catch {
                    throw .process("cannot run \(program): \(error)")
                }
            }
            let text = Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
            switch output.status {
            case .exited(let code): return (text, Swift.Int(code))
            case .signaled(let signal), .stopped(let signal): return (text, 128 + Swift.Int(signal))
            }
        }

        private static func reached(
            _ asked: [Swift.String],
            after answers: Answers,
            from place: Answers.Place,
            of operations: Swift.Int
        ) -> Answers.Place {
            guard asked.first == "--cases" else {
                let known = answers.cases.keys.filter { $0 >= place.number }.max() ?? place.number
                return answers.place(after: known, of: operations)
            }
            let numbers = asked[1].split(separator: ",").compactMap { $0.split(separator: ":").first.flatMap { Swift.Int($0) } }
            for number in numbers where (answers.cases[number]?.count ?? 0) < operations { return answers.place(after: number, of: operations) }
            return (place.number, place.operation)
        }
    }
#endif
