#if Command
    import Async_Fanout
    import File_System
    import Rule
    import Rule_Composition
    import Rule_Fork
    internal import Package

    extension Rule.Application.Fork.Eval.Sides {
        typealias Counter = Rule.Application.Fork.Eval.Counter
        typealias Found = Rule.Application.Fork.Eval.Found
        typealias Reached = Rule::Rule.Fork.Eval.Reached
        typealias Harness = Rule::Rule.Fork.Eval.Harness

        func benchmarks(_ counter: Counter, reached: Reached) async throws(Rule::Rule.Error) -> Found {
            let folders = Self.folders(of: original)
            guard !folders.isEmpty else { return Found() }
            for top in Swift.Set(folders.compactMap { $0.split(separator: "/").first.map(Swift.String.init) }) {
                Rule.Application.Sweep.remove("\(fork)/\(top)")
                try await Rule.Application.Conformances.copy("\(original)/\(top)", to: "\(fork)/\(top)", build: ".build")
            }
            for side in [original, fork] { try Self.raise(side) }
            return try await measured(folders, counter, reached: reached)
        }

        func package(_ counter: Counter, reached: Reached) async throws(Rule::Rule.Error) -> Found {
            if Rule.CI.Command.text(atPath: "\(fork)/Benchmarks/Package.swift") == nil { return try await input(counter) }
            guard Rule.CI.Command.text(atPath: "\(original)/Benchmarks/Package.swift") == nil,
                Rule.CI.Command.text(atPath: "\(fork)/Benchmarks/Package.swift") != nil
            else { return Found() }
            try await Rule.Application.Conformances.copy("\(fork)/Benchmarks", to: "\(original)/Benchmarks", build: ".build")
            return try await measured(["Benchmarks"], counter, reached: reached)
        }

        private func measured(_ folders: [Swift.String], _ counter: Counter, reached: Reached) async throws(Rule::Rule.Error) -> Found {
            var found = Found()
            for folder in folders {
                let below = folder.isEmpty ? "" : "/\(folder)"
                guard let manifest = Rule.CI.Command.text(atPath: "\(original)\(below)/Package.swift"), let (harness, targets) = Harness.found(in: manifest) else { continue }
                do throws(Rule::Rule.Error) {
                    for side in [original, fork] { Rule.Application.Sweep.remove("\(side)\(below)/Package.resolved") }
                    switch harness {
                    case .benchmark: found.add(try await timed(below, counter))
                    case .collections: found.add(try await tasks(below, targets, counter, reached: reached))
                    case .plain: found.add(try await executables(below, targets, counter))
                    }
                } catch {
                    found.unmeasured.append(.init(suite: folder.isEmpty ? targets.joined(separator: ", ") : folder, reason: "\(error)"))
                }
            }
            return found
        }

        static func folders(of original: Swift.String) -> [Swift.String] {
            packages(of: original).filter { folder in
                Rule.CI.Command.text(atPath: "\(original)\(folder.isEmpty ? "" : "/\(folder)")/Package.swift").flatMap(Harness.found) != nil
            }
        }

        static func packages(of original: Swift.String) -> [Swift.String] {
            var folders = [""]
            var next = Rule.Application.Fork.Surface.entries(of: original).filter { $0.lowercased().contains("benchmark") }
            while !next.isEmpty {
                let folder = next.removeFirst()
                let path = "\(original)/\(folder)"
                if Rule.CI.Command.text(atPath: "\(path)/Package.swift") != nil { folders.append(folder) }
                guard folder.split(separator: "/").count < 3 else { continue }
                next += Rule.Application.Fork.Surface.entries(of: path).filter { !$0.hasPrefix(".") && !$0.contains(".") }.map { "\(folder)/\($0)" }
            }
            return folders
        }

        static func raise(_ side: Swift.String) throws(Rule::Rule.Error) {
            for folder in packages(of: side) where !folder.isEmpty {
                let path = "\(side)/\(folder)/Package.swift"
                guard let manifest = Rule.CI.Command.text(atPath: path) else { continue }
                try Rule.Application.Compose.write(Harness.raised(manifest), at: path)
            }
        }
    }

    extension Rule.Application.Fork.Eval.Sides {
        private func timed(_ below: Swift.String, _ counter: Counter) async throws(Rule::Rule.Error) -> Found {
            let before = try await Self.thresholds(of: original + below, into: "\(work)/thresholds-original", counter)
            let after = try await Self.thresholds(of: fork + below, into: "\(work)/thresholds-fork", counter)
            return Found(
                before.keys.sorted().map { suite in
                    (suite, .success(before[suite] ?? .init()), after[suite].map(Found.Outcome.success) ?? .failure(.process("the benchmark gave no measure")))
                }
            )
        }

        private static func thresholds(
            of package: Swift.String,
            into folder: Swift.String,
            _ counter: Counter
        ) async throws(Rule::Rule.Error) -> [Swift.String: Rule::Rule.Fork.Eval.Amounts] {
            Rule.Application.Sweep.remove(folder)
            try Rule.Application.Compose.make(folder)
            let metrics = ["mallocCountTotal", "instructions", "cpuTotal", "wallClock"].flatMap { ["--metric", $0] }
            _ = try await counter.run(
                Counter.steady + ["swift", "package", "--disable-sandbox", "--allow-writing-to-directory", folder, "benchmark"]
                    + ["--format", "metricP90AbsoluteThresholds", "--path", folder, "--no-progress"] + metrics,
                in: package
            )
            var found: [Swift.String: Rule::Rule.Fork.Eval.Amounts] = [:]
            for entry in Rule.Application.Fork.Surface.entries(of: folder) where entry.hasSuffix(".p90.json") {
                guard let text = Rule.CI.Command.text(atPath: "\(folder)/\(entry)"), let amounts = Rule::Rule.Fork.Eval.Amounts(thresholds: text) else { continue }
                found[Swift.String(entry.dropLast(".p90.json".count))] = amounts
            }
            guard !found.isEmpty else { throw .process("package-benchmark wrote no measure") }
            return found
        }
    }

    extension Rule.Application.Fork.Eval.Sides {
        static let passes = 200

        private func tasks(_ below: Swift.String, _ targets: [Swift.String], _ counter: Counter, reached: Reached) async throws(Rule::Rule.Error) -> Found {
            let sources = try Rule.Application.Fork.Own.sources(of: original).map(\.text)
            var found = Found()
            for target in targets {
                do throws(Rule::Rule.Error) {
                    let before = "\(try await Self.built(target, in: original + below, counter))/\(target)"
                    let after = "\(try await Self.built(target, in: fork + below, counter))/\(target)"
                    let listed = try await counter.run([before, "run", "--dry-run", "none"])
                    found.add(await Self.counted(Harness.tasks(listed, of: sources), before: before, after: after, counter, reached: reached))
                } catch {
                    found.unmeasured.append(.init(suite: target, reason: "\(error)"))
                }
            }
            return found
        }

        private static func counted(
            _ tasks: [Swift.String],
            before: Swift.String,
            after: Swift.String,
            _ counter: Counter,
            reached: Reached
        ) async -> Found {
            let outcomes = await Async.Fanout().map(tasks) { task in
                (task, await Self.passed(task, "original", before, counter), await Self.passed(task, "fork", after, counter))
            }
            var found = Found(outcomes)
            guard counter.valgrind else { return found }
            let instructions = await Async.Fanout().map(Rule::Rule.Fork.Eval.Measure.slower(found.measures, known: reached)) { task in
                (task, await Self.instructions(task, before, counter), await Self.instructions(task, after, counter))
            }
            for (task, first, last) in instructions {
                guard let first, let last else { continue }
                found.measures.append(.init(suite: task, metric: .instructions, before: first, after: last))
            }
            return found
        }

        private static func instructions(_ task: Swift.String, _ program: Swift.String, _ counter: Counter) async -> Swift.Int? {
            guard let once = await counter.instructions(Self.pass(task, program, 1, into: "\(counter.records)/none")),
                let more = await counter.instructions(Self.pass(task, program, 1 + Self.passes, into: "\(counter.records)/none"))
            else { return nil }
            return Swift.max(0, more - once) / Self.passes
        }

        private static func passed(
            _ task: Swift.String,
            _ side: Swift.String,
            _ program: Swift.String,
            _ counter: Counter
        ) async -> Found.Outcome {
            do throws(Rule::Rule.Error) {
                return .success(try await Self.amounts(task, side, program, counter))
            } catch {
                return .failure(error)
            }
        }

        private static func amounts(
            _ task: Swift.String,
            _ side: Swift.String,
            _ program: Swift.String,
            _ counter: Counter
        ) async throws(Rule::Rule.Error) -> Rule::Rule.Fork.Eval.Amounts {
            let record = "\(counter.records)/\(Package::Package.Module(of: "\(side) \(task)").name)"
            let once = try await counter.count(Self.pass(task, program, 1, into: record), as: "\(side) once \(task)", instructions: false)
            let more = try await counter.count(Self.pass(task, program, 1 + Self.passes, into: record), as: "\(side) more \(task)", instructions: false)
            var amounts = more.less(once, over: Self.passes)
            amounts.values[.cpu] = nil
            amounts.values[.wall] = Rule.CI.Command.text(atPath: record).flatMap(Rule::Rule.Fork.Eval.Amounts.nanoseconds)
            Rule.Application.Sweep.remove(record)
            return amounts
        }

        private static func pass(_ task: Swift.String, _ program: Swift.String, _ passes: Swift.Int, into record: Swift.String) -> [Swift.String] {
            [program, "run", "--tasks", task, "--sizes", "1024", "--cycles", "1", "--iterations", "\(passes)", "--min-duration", "0s"]
                + ["--mode", "replace-all", record]
        }

        private static func built(_ target: Swift.String, in package: Swift.String, _ counter: Counter) async throws(Rule::Rule.Error) -> Swift.String {
            _ = try await counter.run(["swift", "build", "-c", "release", "--product", target], in: package)
            return try await Self.products(of: package, counter)
        }
    }

    extension Rule.Application.Fork.Eval.Sides {
        private func executables(_ below: Swift.String, _ targets: [Swift.String], _ counter: Counter) async throws(Rule::Rule.Error) -> Found {
            var outcomes: [(suite: Swift.String, before: Found.Outcome, after: Found.Outcome)] = []
            for target in targets {
                let before = await Self.executable(target, "original", in: original + below, counter)
                outcomes.append((target, before, await Self.executable(target, "fork", in: fork + below, counter)))
            }
            return Found(outcomes)
        }

        private static func executable(_ target: Swift.String, _ side: Swift.String, in package: Swift.String, _ counter: Counter) async -> Found.Outcome {
            do throws(Rule::Rule.Error) {
                let folder = try await Self.built(target, in: package, counter)
                return .success(try await counter.count(["\(folder)/\(target)"], as: "\(side) \(target)"))
            } catch {
                return .failure(error)
            }
        }
    }
#endif
