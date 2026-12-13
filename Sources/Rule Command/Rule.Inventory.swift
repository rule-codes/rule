import Process
import Rule
import Rule_Composition

extension Rule.Inventory {
    static let help: Swift.String =
        "A local copy of rule.codes' inventory (default: fetched from \(Rule.Inventory.location))."

    static func obtain(_ path: Swift.String) async throws(Rule.Error) -> Self {
        try Self(Swift.Array(try await text(path).utf8))
    }

    static func text(_ path: Swift.String) async throws(Rule.Error) -> Swift.String {
        try await text(path, from: location, as: "rule.codes' inventory", option: "--inventory")
    }

    static func text(
        _ path: Swift.String,
        from location: Swift.String,
        as subject: Swift.String,
        option: Swift.String
    ) async throws(Rule.Error) -> Swift.String {
        guard path.isEmpty else {
            return try await Rule.Application.Compose.blocking { () throws(Rule.Error) in
                try Rule.Composition.text(at: try Rule.Application.Compose.path(path))
            }
        }
        return try await Rule.Application.Compose.blocking { () throws(Rule.Error) in
            let output: Process.Output
            do throws(Process.Error) {
                output = try Process.Spawn.run(
                    .init(
                        executable: "curl",
                        arguments: ["--fail", "--silent", "--show-error", "--location", "--max-time", "60", location],
                        stdout: .pipe,
                        stderr: .pipe
                    )
                )
            } catch {
                throw .process("cannot run curl to fetch \(subject): \(error); give a copy with \(option) <path>")
            }
            guard case .exited(0) = output.status else {
                let said = Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self)
                    .split(whereSeparator: \.isNewline).joined(separator: " ")
                throw .process(
                    "cannot fetch \(subject) from \(location): curl ended \(output.status)"
                        + (said.isEmpty ? "" : ": \(said)") + "; give a copy with \(option) <path>"
                )
            }
            return Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
        }
    }
}
