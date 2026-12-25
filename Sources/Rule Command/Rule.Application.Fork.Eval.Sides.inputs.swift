#if Command
    import Rule
    import Rule_Composition
    import Rule_Fork

    extension Rule.Application.Fork.Eval.Sides {
        typealias Side = Rule.Application.Fork.Input.Side

        static let inputs = 300

        func input(_ counter: Counter) async throws(Rule::Rule.Error) -> Found {
            let folder = "\(fork)/\(Rule::Rule.Fork.Input.folder)"
            guard Rule.CI.Command.text(atPath: "\(folder)/main.swift") != nil else { return Found() }
            _ = try await Side.adapt(original, with: folder, until: counter.end)
            let (before, after) = (try await self.built(original, folder, "original", counter), try await self.built(fork, folder, "fork", counter))
            let theirs = try await before.answers(from: 0, count: Self.inputs).get()
            let ours = try await after.answers(from: 0, count: Self.inputs).get()
            let differing = Swift.Set(theirs.differing(from: ours))
            let alike = theirs.cases.keys.sorted().filter { number in
                !differing.contains(number) && !(theirs.cases[number] ?? []).contains { $0.kind == .ends }
            }
            guard !alike.isEmpty else { throw .process("the two sides answer no input alike") }
            let cases = ["--cases", alike.map(Swift.String.init).joined(separator: ",")]
            let floors = (
                before: try await Self.measured("", of: before, "original", cases, nil, counter).get(),
                after: try await Self.measured("", of: after, "fork", cases, nil, counter).get()
            )
            var outcomes: [(suite: Swift.String, before: Found.Outcome, after: Found.Outcome)] = []
            for operation in after.operations {
                let first = await Self.measured(operation, of: before, "original", cases, floors.before, counter)
                let last = await Self.measured(operation, of: after, "fork", cases, floors.after, counter)
                outcomes.append((operation, first, last))
            }
            return Found(outcomes)
        }

        private func built(_ package: Swift.String, _ folder: Swift.String, _ side: Swift.String, _ counter: Counter) async throws(Rule::Rule.Error) -> Side {
            let directory = "\(work)/input/\(side)"
            try await Side.lay(package, with: folder, into: directory)
            return try await Side(built: directory, seed: 1, until: counter.end)
        }

        private static func measured(
            _ operation: Swift.String,
            of side: Side,
            _ name: Swift.String,
            _ cases: [Swift.String],
            _ floor: Rule::Rule.Fork.Eval.Amounts?,
            _ counter: Counter
        ) async -> Found.Outcome {
            do throws(Rule::Rule.Error) {
                let program = [side.program, "--seed", "\(side.seed)", "--measure", operation] + cases
                let counted = try await counter.count(program, as: "\(name) input \(operation)", variables: side.frameworks)
                return .success(floor.map { counted.less($0) } ?? counted)
            } catch {
                return .failure(error)
            }
        }
    }
#endif
