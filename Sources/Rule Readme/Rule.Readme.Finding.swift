#if Command
    internal import Rule

    extension Rule.Readme {
        package enum Finding: Sendable, Hashable {
            case differs
            case interfaceStale
            case noticeLost
        }
    }

    extension Rule.Readme.Finding {
        package var code: Swift.String {
            switch self {
            case .differs: "README-GENERATED"
            case .interfaceStale: "README-INTERFACE-STALE"
            case .noticeLost: "README-NOTICE"
            }
        }

        package var message: Swift.String {
            switch self {
            case .differs:
                "README.md is not the README `rule codes readme` writes; write it with the generator."

            case .interfaceStale:
                "rule.codes' interface record is of a commit with other sources, so the README is not compared with it; "
                    + "the next sweep records the interface of this one."

            case .noticeLost:
                "README.md has no `## Notice` section, but an earlier version held one; a third-party licence notice stays. "
                    + "`rule codes readme --write` puts it back word for word."
            }
        }
    }
#endif
