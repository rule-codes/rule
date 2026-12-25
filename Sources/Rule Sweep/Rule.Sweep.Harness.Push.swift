#if Command
    package import Git
    package import JSON
    package import Rule

    extension Rule.Sweep.Harness {
        package enum Push: Swift.Sendable, Swift.Equatable {
            case due
            case left(Swift.String)
        }
    }

    extension Rule.Sweep.Harness.Push {
        package init(proven: Swift.String, patched: Swift.Bool, main: Swift.Result<Swift.String, Rule.Error>) {
            guard patched else {
                self = .left("its patch is missing")
                return
            }
            switch main {
            case .failure(let error):
                self = .left("main could not be read: \(error)")

            case .success(let head) where head != proven:
                self = .left("main moved from \(proven.prefix(7)) to \(head.prefix(7)); the change was proven on \(proven.prefix(7))")

            case .success:
                self = .due
            }
        }

        package static func line(
            name: Swift.String,
            owner: Swift.String,
            proven: Swift.String,
            tool: Swift.String,
            commit: Git.Object.ID?,
            reason: Swift.String
        ) -> JSON {
            .object([
                ("name", .string(name)),
                ("owner", .string(owner)),
                ("sha", .string(proven)),
                ("tool", .string(tool)),
                ("outcome", .string(commit == nil ? "left" : "pushed")),
                ("commit", commit.map { .string($0.description) } ?? .null),
                ("reason", .string(reason)),
            ])
        }
    }
#endif
