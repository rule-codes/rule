#if Command
    package import Git
    internal import Rule

    extension Rule.Fork.Follow {
        package func report(renamed: [Git.Path: Git.Path]) -> [Swift.String] {
            let lost = Swift.Set(lost)
            let orphans = Swift.Set(orphans)
            var lines: [Swift.String] = []
            lines += Self.section("test files taken from the upstream", tests) { path in
                lost.contains(path) ? "\(path) (the fork's own change to it is gone)" : "\(path)"
            }
            lines += Self.section("source files that are new in the upstream, taken", new) { path in
                orphans.contains(path) ? "\(path) (the fork has no file of this target: remove it if the fork has replaced the target)" : "\(path)"
            }
            lines += Self.section("files the fork left unchanged, taken as the upstream changed them", changed) { "\($0)" }
            lines += Self.section("files the upstream changed and the fork has replaced, added or removed, left as the fork has them", kept) { "\($0)" }
            lines += Self.section("files that are new in the upstream and belong to no target, not taken", left) { "\($0)" }
            lines += Self.section("files the upstream deleted", deletions) { deletion in
                let gone = lost.contains(deletion.path) ? ", with the fork's own change to it" : ""
                let name = renamed[deletion.path].map { "; the upstream renamed it to \($0)" } ?? ""
                return "\(deletion.path) (\(deletion.standing.rawValue)\(gone)\(name))"
            }
            return lines
        }

        private static func section<Item>(
            _ title: Swift.String,
            _ items: [Item],
            _ line: (Item) -> Swift.String
        ) -> [Swift.String] {
            ["\(title): \(items.count)"] + items.map { "  \(line($0))" }
        }
    }
#endif
