#if Command
    internal import Rule
    import Rule_Composition
    package import Sweep

    extension Rule.Sweep {
        package enum Outage {
        }
    }

    extension Rule.Sweep.Outage {
        static let network = [
            "Failed to clone", "Could not resolve host", "no connectivity", "Failed to connect", "unable to access", "cannot clone", "Connection reset",
            "Connection timed out", "Operation timed out", "early EOF", "unexpected disconnect", "The requested URL returned error: 5",
        ]

        package static let memory = "it may have run out of memory"

        static let machine = ["No space left on device", memory, "Input/output error", "Resource temporarily unavailable"]

        static let refusals = ["could not read Username for", "Cannot prompt because user interactivity has been disabled"]

        package static let unreadable = "a repository this runner cannot read"

        package static func refused(in text: Swift.String) -> Swift.Bool {
            refusals.contains { text.contains($0) }
        }

        package static func kind(in text: Swift.String) -> Sweep::Sweep.Attempt.Kind? {
            if machine.contains(where: { text.contains($0) }) { return .machine }
            if network.contains(where: { text.contains($0) }) { return .network }
            return nil
        }

        package static func crash(in log: Swift.String) -> Swift.String? {
            let signs = ["compile command failed due to ", "Please submit a bug report"]
            let line = Rule.Composition.Log.plain(log).split(separator: "\n").first { line in signs.contains { line.contains($0) } }
            return line.map { Swift.String($0.prefix(300)) }
        }

        package static func killed(in log: Swift.String) -> Swift.Bool {
            ["unexpected signal code 9", "exited with signal 9", "signal SIGKILL"].contains { log.contains($0) }
        }

        package static func unjudged(step: Swift.String, killed: Swift.Bool, error: Swift.String, log: Swift.String) -> Sweep::Sweep.Attempt.Kind? {
            if killed { return .memory }
            if step == "test" { return nil }
            if let kind = kind(in: error) { return kind }
            return step == "resolve" && !refused(manifest: log) ? .failed : nil
        }

        static func refused(manifest log: Swift.String) -> Swift.Bool {
            Rule.Composition.Log.plain(log).split(separator: "\n").contains { line in
                line.contains("Invalid manifest") || line.contains("Package.swift:") && line.contains(": error: ")
            }
        }

        package static func trailing(_ attempts: [Sweep::Sweep.Attempt]) -> Swift.Int {
            attempts.reversed().prefix { $0.kind.isOutside }.count
        }
    }

    extension Rule.Sweep.Outage {
        package static let most = 3
    }
#endif
