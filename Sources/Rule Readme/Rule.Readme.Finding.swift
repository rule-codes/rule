internal import Rule

extension Rule.Readme {
    package enum Finding: Sendable, Hashable {
        case differs
        case unlawful(protocol: Swift.String)
        case unstated(bullet: Swift.String)
        case noticeLost
    }
}

extension Rule.Readme.Finding {
    package var code: Swift.String {
        switch self {
        case .differs: "README-GENERATED"
        case .unlawful: "README-PROTOCOL-LAW"
        case .unstated: "README-LAW-BULLET"
        case .noticeLost: "README-NOTICE"
        }
    }

    package var message: Swift.String {
        switch self {
        case .differs:
            "README.md is not the README `rule codes readme` writes; write it with the generator."

        case .unlawful(let name):
            "the package protocol `\(name)` has no law function in a Test Support target that checks a conformer."

        case .unstated(let bullet):
            "the law bullet \"\(bullet.count > 100 ? Swift.String(bullet.prefix(100)) + "…" : bullet)\" is stated by no law function."

        case .noticeLost:
            "README.md has no `## Notice` section, but an earlier version held one; a third-party licence notice stays. "
                + "`rule codes readme --write` puts it back word for word."
        }
    }
}
