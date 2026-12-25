#if Command
    import Environment
    import Rule
    import Rule_Composition
    import Rule_Fork
    internal import Package

    extension Rule.Application.Fork.Eval {
        struct Counter: Sendable {
            let library: Swift.String
            let records: Swift.String
            let valgrind: Swift.Bool
            let end: Swift.ContinuousClock.Instant

            init(work: Swift.String, end: Swift.ContinuousClock.Instant) async throws(Rule::Rule.Error) {
                self.end = end
                records = "\(work)/counts"
                Rule.Application.Sweep.remove(records)
                try Rule.Application.Compose.make(records)
                #if os(macOS)
                    library = "\(records)/count.dylib"
                #else
                    library = "\(records)/count.so"
                #endif
                try Rule.Application.Compose.write(Rule::Rule.Fork.Eval.Probe.source, at: "\(records)/count.c")
                let compiled = try await Rule.Application.Sweep.step(
                    ["clang", "-O2", "-shared", "-fPIC", "\(records)/count.c", "-o", library],
                    until: end
                )
                guard compiled.code == 0 else { throw .process("the counter does not compile: \(compiled.err)") }
                #if os(Linux)
                    valgrind = try await Rule.Application.Sweep.step(["valgrind", "--version"], until: end).code == 0
                #else
                    valgrind = false
                #endif
            }
        }
    }

    extension Rule.Application.Fork.Eval.Counter {
        static let steady = ["env", "SWIFT_BACKTRACE=enable=no", "SWIFT_DETERMINISTIC_HASHING=1"]

        func count(
            _ program: [Swift.String],
            as name: Swift.String,
            instructions: Swift.Bool = true,
            ending: Swift.Bool = true,
            variables: [Swift.String] = []
        ) async throws(Rule::Rule.Error) -> Rule::Rule.Fork.Eval.Amounts {
            #if os(macOS)
                let preload = "DYLD_INSERT_LIBRARIES=\(library)"
            #else
                let preload = "LD_PRELOAD=\(library)"
            #endif
            var least: Rule::Rule.Fork.Eval.Amounts?
            for number in 0..<2 {
                let record = "\(records)/\(Package::Package.Module(of: name).name)-\(number).jsonl"
                Rule.Application.Sweep.remove(record)
                let ran = try await run(Self.steady + variables + ["\(Rule::Rule.Fork.Eval.Probe.variable)=\(record)", preload] + program, ending: ending)
                guard let text = Rule.CI.Command.text(atPath: record), let amounts = Rule::Rule.Fork.Eval.Amounts(probe: text) else {
                    throw .process("the program left no counts: \(Self.tail(ran))")
                }
                Rule.Application.Sweep.remove(record)
                least = least?.least(amounts) ?? amounts
            }
            guard var amounts = least else { throw .process("nothing ran") }
            if instructions, valgrind, amounts.values[.instructions] == nil {
                amounts.values[.instructions] = await self.instructions(program, ending: ending, variables: variables)
            }
            return amounts
        }

        func instructions(_ program: [Swift.String], ending: Swift.Bool = true, variables: [Swift.String] = []) async -> Swift.Int? {
            guard valgrind else { return nil }
            let tool = ["valgrind", "--trace-children=yes", "--tool=cachegrind", "--cache-sim=no", "--cachegrind-out-file=/dev/null"]
            do throws(Rule::Rule.Error) {
                return Rule::Rule.Fork.Eval.Amounts.instructions(valgrind: try await run(Self.steady + variables + tool + program, ending: ending))
            } catch {
                return nil
            }
        }

        func run(_ program: [Swift.String], in directory: Swift.String? = nil, ending: Swift.Bool = true) async throws(Rule::Rule.Error) -> Swift.String {
            let ran = try await Rule.Application.Sweep.step(program, in: directory, until: end)
            if ran.late || Swift.ContinuousClock.now >= end { throw .process("the time was up") }
            guard ran.code == 0 || !ending else { throw .process("it ended \(ran.code): \(Self.tail(ran.out + "\n" + ran.err))") }
            return ran.out + "\n" + ran.err
        }

        static func tail(_ text: Swift.String) -> Swift.String {
            let lines = text.split(separator: "\n")
            let errors = lines.filter { $0.contains("error:") }
            return (errors.isEmpty ? lines.suffix(3) : errors.prefix(3)).joined(separator: " ")
        }
    }
#endif
