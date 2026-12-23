#if Command
    import File_System
    import Process
    import Rule

    extension Rule.Application.Sweep.Macos {
        struct Log {
            let work: Swift.String
            var text: Swift.String = ""
            var count: Swift.Int = 0

            init(work: Swift.String) {
                self.work = work
            }
        }
    }

    extension Rule.Application.Sweep.Macos.Log {
        mutating func say(_ line: Swift.String) {
            guard !line.isEmpty else { return }
            text += line.hasSuffix("\n") ? line : line + "\n"
        }

        mutating func run(_ program: [Swift.String], in directory: Swift.String? = nil) async throws(Rule::Rule.Error) -> Swift.Int32 {
            count += 1
            let folder = File.Directory(try Rule.Application.Compose.path(directory ?? work))
            let ran = try await Rule.Application.Compose().run(
                ["/usr/bin/env"] + program,
                shown: program.joined(separator: " "),
                in: folder,
                log: "\(work)/logs/\(count).log"
            )
            say("$ \(program.joined(separator: " "))\n\(ran.text)")
            if case .exited(let code) = ran.status { return Swift.Int32(code) }
            return -1
        }
    }
#endif
