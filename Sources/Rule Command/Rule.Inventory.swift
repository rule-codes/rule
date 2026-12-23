#if Command
    import Process
    import Rule
    import Rule_Composition

    extension Rule.Inventory {
        static let help: Swift.String =
            "A local copy of rule.codes' inventory (default: fetched from \(Rule.Inventory.location), each library "
            + "under the class census computed at \(Rule.Inventory.catalogue))."

        static let attempts: Swift.Int = 4

        static func obtain(_ path: Swift.String) async throws(Rule.Error) -> Self {
            try Self(Swift.Array(try await text(path).utf8))
        }

        static func text(_ path: Swift.String) async throws(Rule.Error) -> Swift.String {
            let placement = try await text(path, from: location, as: "rule.codes' inventory", option: "--inventory")
            guard path.isEmpty else { return placement }
            let classes = try await text("", from: catalogue, as: "census's catalogue of classes", option: "--inventory")
            return try computed(Swift.Array(placement.utf8), by: Swift.Array(classes.utf8))
        }

        static func text(
            _ path: Swift.String,
            from location: Swift.String,
            as subject: Swift.String,
            option: Swift.String,
            pause: Swift.Duration = .seconds(5)
        ) async throws(Rule.Error) -> Swift.String {
            guard path.isEmpty else {
                return try await Rule.Application.Compose.blocking { () throws(Rule.Error) in
                    try Rule.Composition.text(at: try Rule.Application.Compose.path(path))
                }
            }
            return try await Self.retrying(subject, from: location, option: option, pause: pause) { () async throws(Rule.Error) in
                try await Rule.Application.Compose.blocking { () throws(Rule.Error) in try Self.attempt(location) }
            }
        }

        static func attempt(_ location: Swift.String, writing trailer: Swift.String? = nil) throws(Rule.Error) -> (text: Swift.String?, said: Swift.String, again: Swift.Bool) {
            let output: Process.Output
            do throws(Process.Error) {
                output = try Process.Spawn.run(
                    .init(
                        executable: "curl",
                        arguments: ["--fail", "--silent", "--show-error", "--location", "--max-time", "60"] + (trailer.map { ["--write-out", $0] } ?? []) + [location],
                        stdout: .pipe,
                        stderr: .pipe
                    )
                )
            } catch {
                throw .process("cannot run curl: \(error)")
            }
            guard case .exited(let status) = output.status else {
                return (nil, "curl ended \(output.status)", false)
            }
            guard status != 0 else { return (Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self), "", false) }
            let said = Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self)
                .split(whereSeparator: \.isNewline).joined(separator: " ")
            return (nil, "curl ended \(output.status)" + (said.isEmpty ? "" : ": \(said)"), Self.transient(status: status, said: said))
        }

        static func transient(status: Swift.Int32, said: Swift.String) -> Swift.Bool {
            switch status {
            case 5, 6, 7, 28, 35, 52, 55, 56:
                return true

            case 22:
                guard let range = said.firstRange(of: "returned error: ") else { return false }
                let code = Swift.Int(said[range.upperBound...].prefix { $0.isNumber }) ?? 0
                return code >= 500 || code == 408 || code == 429

            default:
                return false
            }
        }

        static func retrying(
            _ subject: Swift.String,
            from location: Swift.String,
            option: Swift.String,
            attempts: Swift.Int = attempts,
            pause: Swift.Duration,
            clock: some Swift.Clock<Swift.Duration> = Swift.ContinuousClock(),
            _ attempt: () async throws(Rule.Error) -> (text: Swift.String?, said: Swift.String, again: Swift.Bool)
        ) async throws(Rule.Error) -> Swift.String {
            var said = ""
            var tried = 0
            while tried < Swift.max(attempts, 1) {
                tried += 1
                let answer = try await attempt()
                if let text = answer.text { return text }
                said = answer.said
                guard answer.again, tried < attempts else { break }
                do { try await clock.sleep(for: pause * tried) } catch {}
            }
            throw .unmeasured(
                "cannot read \(subject) from \(location) (\(tried) of \(attempts) attempts): \(said); give a copy with \(option) <path>"
            )
        }
    }
#endif
