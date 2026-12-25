#if Command
    import Git
    import Rule

    extension Rule.Sweep.Expectations {
        struct Change: Sendable, Hashable {
            var path: Git::Git.Path
        }
    }

    extension Rule.Sweep.Expectations.Change {
        var folders: [Swift.Substring] { path.components.dropLast() }

        var name: Swift.String { Swift.String((path.components.last ?? "").dropLast(".swift".count)) }

        var target: Swift.String? { folders.first == "Sources" && folders.count > 1 ? Swift.String(folders[1]) : nil }

        var isReference: Swift.Bool { folders.contains("__Snapshots__") }

        var isTest: Swift.Bool { path.description.hasSuffix(".swift") && !isReference && folders.first != "Sources" && folders.contains { $0.hasSuffix("Tests") } }

        var isSource: Swift.Bool { path.description.hasSuffix(".swift") && !isReference && !isTest && path != "Package.swift" }
    }

    extension Rule.Sweep.Expectations.Change {
        static func parse(_ patch: Swift.String) -> [Self] {
            patch.split(separator: "\n").compactMap { line -> Self? in
                guard line.hasPrefix("diff --git a/") else { return nil }
                let rest = line.dropFirst("diff --git a/".count)
                return Git::Git.Path(rawValue: Swift.String(rest.prefix((rest.count - " b/".count) / 2))).map { Self(path: $0) }
            }
        }
    }
#endif
