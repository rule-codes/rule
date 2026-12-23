#if Command
    public import Git
    public import Rule

    extension Rule.Repository.Policy {
        public enum Prose {}
    }

    extension Rule.Repository.Policy.Prose {
        public static let extensions: Swift.Set<Swift.String> = ["md", "markdown", "mdx"]

        public static func findings(in tracked: [Git.Path], repository: Rule::Rule.Repository.Slug) -> [Git.Path] {
            guard !Admitted.repositories.contains(repository.description) else { return [] }
            let communityHealth = repository.description.split(separator: "/").last == ".github"
            let packaged = Swift.Set(
                tracked.filter { $0.description.hasSuffix("/Package.swift") }.flatMap { manifest in
                    let directory = Swift.String(manifest.description.dropLast("Package.swift".count))
                    return Admitted.package.map { directory + $0 }
                }
            )
            return tracked.filter { path in
                isProse(path) && !packaged.contains(path.description) && !isAdmitted(path, communityHealth: communityHealth)
            }
            .sorted()
        }

        public static func message(_ path: Git.Path) -> Swift.String {
            "`\(path)` is prose outside README.md. A repository's prose is one README.md per package, the root's and each "
                + "nested package's, written for agents to read first; fold this into it or delete it. Admitted besides: LICENSE.md, LICENSE-COMMERCIAL.md and "
                + "NOTICE.md beside each of those README.md, an organization's community-health files in its .github repository, DocC catalogs, and test fixtures under a tests directory's fixtures."
        }

        static func isProse(_ path: Git.Path) -> Swift.Bool {
            guard let name = path.components.last, let dot = name.lastIndex(of: ".") else { return false }
            return extensions.contains(name[name.index(after: dot)...].lowercased())
        }

        static func isFixture(_ components: [Swift.Substring]) -> Swift.Bool {
            let directories = components.dropLast().map { $0.lowercased() }
            guard let tests = directories.firstIndex(of: "tests") else { return false }
            return directories[(tests + 1)...].contains("fixtures")
        }

        static func isAdmitted(_ path: Git.Path, communityHealth: Swift.Bool) -> Swift.Bool {
            let components = path.components
            if components.dropLast().contains(where: { $0.hasSuffix(".docc") }) { return true }
            if isFixture(components) { return true }
            if Admitted.root.contains(path) { return true }
            guard communityHealth else { return false }
            let relative = components.first == ".github" ? components.dropFirst().joined(separator: "/") : path.description
            if Admitted.organization.contains(relative) { return true }
            let templates = relative.lowercased()
            return templates.hasPrefix("issue_template/") || templates.hasPrefix("pull_request_template")
        }
    }
#endif
