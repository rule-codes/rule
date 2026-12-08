import Process
import Rule
import Rule_Composition

extension Rule.Inventory {
    /// The help every command gives `--inventory`.
    static let help: Swift.String =
        "A local copy of rule.codes' inventory (default: fetched from \(Rule.Inventory.location))."

    /// The inventory every command reads: the copy at `path`, or, when `path` is empty, the document rule.codes
    /// serves at ``location``.
    static func obtain(_ path: Swift.String) async throws(Rule.Error) -> Self {
        try Self(Swift.Array(try await text(path).utf8))
    }

    /// The document's text: the file at `path`, or, when `path` is empty, the one rule.codes serves, fetched with
    /// `curl`. rule has no HTTP client of its own: rule-codes/http-client's network transport is empty on Windows,
    /// and `curl` ships with macOS, Windows and the Linux images rule runs on.
    static func text(_ path: Swift.String) async throws(Rule.Error) -> Swift.String {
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
                throw .process("cannot run curl to fetch rule.codes' inventory: \(error); give a copy with --inventory <path>")
            }
            guard case .exited(0) = output.status else {
                let said = Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self)
                    .split(whereSeparator: \.isNewline).joined(separator: " ")
                throw .process(
                    "cannot fetch rule.codes' inventory from \(location): curl ended \(output.status)"
                        + (said.isEmpty ? "" : ": \(said)") + "; give a copy with --inventory <path>"
                )
            }
            return Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
        }
    }
}
