#if Command
    import Git
    import Product_Macro
    import Rule
    import Rule_Sweep
    import Version

    extension Rule.Application.Tag {
        @Memberwise
        struct Pin: Swift.Sendable, Swift.Equatable {
            var name: Swift.String
            var sha: Swift.String
            var role: Role = .row
            var version: Version.Semantic?
            var earlier: Version.Semantic?
        }
    }

    extension Rule.Application.Tag.Pin {
        var entry: Rule::Rule.Sweep.List.Entry {
            get throws(Rule::Rule.Error) {
                guard let commit = Git.Object.ID(rawValue: sha) else { throw .repository("\(sha) is not the commit of \(name)") }
                let listed: Rule::Rule.Sweep.List.Role =
                    switch role {
                    case .row: .row
                    case .released: .released
                    case .outside: .outside
                    }
                return .init(name: name, sha: commit, role: listed, version: version)
            }
        }
    }
#endif
