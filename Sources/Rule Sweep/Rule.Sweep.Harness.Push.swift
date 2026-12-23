#if Command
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
                self = .left("main moved from \(Self.short(proven)) to \(Self.short(head)); the change was proven on \(Self.short(proven))")

            case .success:
                self = .due
            }
        }

        static func short(_ sha: Swift.String) -> Swift.String {
            Swift.String(sha.prefix(7))
        }

        package static func line(
            name: Swift.String,
            owner: Swift.String,
            proven: Swift.String,
            tool: Swift.String,
            commit: Swift.String?,
            reason: Swift.String
        ) -> JSON {
            .object([
                ("name", .string(name)),
                ("owner", .string(owner)),
                ("sha", .string(proven)),
                ("tool", .string(tool)),
                ("outcome", .string(commit == nil ? "left" : "pushed")),
                ("commit", commit.map(JSON.string) ?? .null),
                ("reason", .string(reason)),
            ])
        }
    }
#endif
