#if Command
    import Git
    import Rule
    import Rule_Sweep
    import Version

    extension Rule.Application.Tag {
        struct Listing: Swift.Sendable, Swift.Equatable {
            var main: Swift.String
            var tags: [Rule::Rule.Sweep.Tag]
            var newest: Rule::Rule.Sweep.Tag?
        }
    }

    extension Rule.Application.Tag.Listing {
        init?(_ text: Swift.String) {
            let main = text.split(separator: "\n").lazy.map { $0.split(separator: "\t") }.first { $0.count == 2 && $0[1] == "refs/heads/main" }
            guard let main else { return nil }
            self.init(
                main: Swift.String(main[0]),
                tags: Rule::Rule.Sweep.Tag.tags(in: text),
                newest: Rule::Rule.Sweep.Tag.latest(in: text)
            )
        }

        func tag(_ version: Version.Semantic) -> Rule::Rule.Sweep.Tag? {
            tags.first { $0.version == version }
        }
    }
#endif
