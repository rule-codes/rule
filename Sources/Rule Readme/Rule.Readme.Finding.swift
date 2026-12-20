internal import Rule

extension Rule.Readme {
    package enum Finding: Sendable, Hashable {
        case differs
        case noticeLost
    }
}

extension Rule.Readme.Finding {
    package var code: Swift.String {
        switch self {
        case .differs: "README-GENERATED"
        case .noticeLost: "README-NOTICE"
        }
    }

    package var message: Swift.String {
        switch self {
        case .differs:
            "README.md is not the README `rule codes readme` writes; write it with the generator."

        case .noticeLost:
            "README.md has no `## Notice` section, but an earlier version held one; a third-party licence notice stays. "
                + "`rule codes readme --write` puts it back word for word."
        }
    }
}
