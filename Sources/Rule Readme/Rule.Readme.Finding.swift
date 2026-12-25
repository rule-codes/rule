#if Command
    package import Rule

    extension Rule.Readme {
        package enum Finding: Sendable, Hashable {
            case differs
            case handwritten([Swift.String])
            case interfaceStale
            case lost(Rule.Readme.Kept)
        }
    }

    extension Rule.Readme.Finding {
        package var code: Swift.String {
            switch self {
            case .differs: "README-GENERATED"
            case .handwritten: "README-HANDWRITTEN"
            case .interfaceStale: "README-INTERFACE-STALE"
            case .lost(.leftOut): "README-LEFT-OUT"
            case .lost(.notice): "README-NOTICE"
            }
        }

        package var message: Swift.String {
            switch self {
            case .differs:
                "README.md is not the README `rule codes readme` writes; write it with the generator."

            case .handwritten(let lines):
                "README.md holds text the generator does not write, so --write leaves the file as it is: "
                    + "\(Self.shown(lines)). Move what must stay to `## Left out`, `## Notice`, the description rule.codes holds "
                    + "or the code, and delete the rest; then the generator writes the README again."

            case .interfaceStale:
                "rule.codes' interface record is of a commit with other sources, so the README is not compared with it; "
                    + "the next sweep records the interface of this one."

            case .lost(let kept):
                "README.md has no `\(kept.rawValue)` section, but an earlier version held one; \(kept.reason). "
                    + "`rule codes readme --write` puts it back word for word."
            }
        }

        package static func shown(_ lines: [Swift.String]) -> Swift.String {
            let more = lines.count > 3 ? " and \(lines.count - 3) more lines" : ""
            return lines.prefix(3).map { Rule.Readme.code(Swift.String($0.prefix(60))) }.joined(separator: ", ") + more
        }
    }
#endif
