#if Command
    package import Rule

    extension Rule.Readme {
        package enum Finding: Sendable, Hashable {
            case differs
            case interfaceStale
            case lost(Rule.Readme.Kept)
        }
    }

    extension Rule.Readme.Finding {
        package var code: Swift.String {
            switch self {
            case .differs: "README-GENERATED"
            case .interfaceStale: "README-INTERFACE-STALE"
            case .lost(.leftOut): "README-LEFT-OUT"
            case .lost(.notice): "README-NOTICE"
            }
        }

        package var message: Swift.String {
            switch self {
            case .differs:
                "README.md is not the README `rule codes readme` writes; write it with the generator."

            case .interfaceStale:
                "rule.codes' interface record is of a commit with other sources, so the README is not compared with it; "
                    + "the next sweep records the interface of this one."

            case .lost(let kept):
                "README.md has no `\(kept.rawValue)` section, but an earlier version held one; \(kept.reason). "
                    + "`rule codes readme --write` puts it back word for word."
            }
        }
    }
#endif
