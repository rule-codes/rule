#if Command
    import File_System
    import Process
    import Rule
    import Rule_Composition

    extension Rule.Application.Sweep.Macos {
        struct Log {
            let work: Swift.String
            var text: Swift.String = ""
            var count: Swift.Int = 0
            var into: Swift.String = ""
            var deadline: Swift.ContinuousClock.Instant? = nil

            init(work: Swift.String, limit: Swift.Duration? = nil) {
                self.work = work
                if let limit { deadline = Swift.ContinuousClock.now.advanced(by: limit) }
            }
        }
    }

    extension Rule.Application.Sweep.Macos.Log {
        mutating func say(_ line: Swift.String) {
            guard !line.isEmpty else { return }
            text += line.hasSuffix("\n") ? line : line + "\n"
        }

        var left: Swift.Duration? {
            deadline.map { Swift.max(.seconds(1), Swift.ContinuousClock.now.duration(to: $0)) }
        }

        mutating func run(_ program: [Swift.String], in directory: Swift.String? = nil) async throws(Rule::Rule.Error) -> Swift.Int32 {
            let ran = try await output(of: program, in: directory)
            say("$ \(program.joined(separator: " "))\n\(ran.text)")
            try keep()
            return ran.code
        }

        mutating func output(
            of program: [Swift.String],
            in directory: Swift.String? = nil
        ) async throws(Rule::Rule.Error) -> (code: Swift.Int32, text: Swift.String) {
            count += 1
            let folder = File.Directory(try Rule.Application.Compose.path(directory ?? work))
            let log = "\(work)/logs/\(count).log"
            let ran = try await Rule.Application.Compose().run(
                ["/usr/bin/env"] + program,
                shown: program.joined(separator: " "),
                in: folder,
                log: log,
                timeout: left,
                silence: deadline == nil ? nil : .seconds(900),
                watching: "\(log).events"
            )
            var text = ran.text
            if let running = Rule.Application.Fork.Surface.text(Rule.Application.Compose.running(of: log)) {
                text += "\nstill running when it was ended:\n\(running)"
            }
            if case .exited(let code) = ran.status { return (Swift.Int32(code), text) }
            return (-1, text)
        }

        private func keep() throws(Rule::Rule.Error) {
            guard !into.isEmpty else { return }
            let lines = Rule::Rule.Composition.Log.plain(text).split(separator: "\n", omittingEmptySubsequences: false)
            try Rule.Application.Compose.make(into)
            try Rule.Application.Compose.write(lines.suffix(400).joined(separator: "\n"), at: "\(into)/log-tail.txt")
        }
    }
#endif
