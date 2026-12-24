#if Command
    public import Git
    public import Rule

    extension Rule.Repository.Policy {
        public enum Tracked {}
    }

    extension Rule.Repository.Policy.Tracked {
        public static func isLibrary(_ class: Swift.String) -> Swift.Bool {
            guard let kind = Rule.Kind(name: `class`) else { return false }
            return kind != .control
        }

        public static func findings(in tracked: [Git.Path], class: Swift.String) -> [Git.Path] {
            guard isLibrary(`class`) else { return [] }
            return tracked.filter { !isAdmitted($0) }.sorted()
        }

        public static func counts(of findings: [Git.Path]) -> [Swift.String: Swift.Int] {
            var counts: [Swift.String: Swift.Int] = [:]
            for path in findings { counts[kind(of: path), default: 0] += 1 }
            return counts
        }

        public static func kind(of path: Git.Path) -> Swift.String {
            let components = path.components
            let name = components.last.map(Swift.String.init) ?? path.description
            if Admitted.c.contains(`extension`(of: name)) { return "C outside a Shims target" }
            if components.contains(where: { $0 == "__Snapshots__" }) { return "snapshot" }
            if components.dropLast().contains(where: { $0.hasSuffix(".docc") }) { return "DocC catalog" }
            guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return name }
            let suffix = Swift.String(name[name.index(after: dot)...]).lowercased()
            return suffix == "md" ? name : "*." + suffix
        }

        public static func message(_ path: Git.Path, class: Swift.String) -> Swift.String {
            "`\(path)` (\(kind(of: path))) is a kind of file a library does not track; this repository's class is \(`class`). "
                + "A library tracks Swift, README.md, LICENSE.md, LICENSE-COMMERCIAL.md, .gitignore, .spi.yml and YAML under "
                + ".github, C, headers and module maps only in a target named … Shims, and Migrations.lock only under Tests or in a "
                + "target named … Schema. Remove it, or fold what it holds into Swift."
        }

        static func `extension`(of name: Swift.String) -> Swift.String {
            guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return "" }
            return Swift.String(name[name.index(after: dot)...]).lowercased()
        }

        static func isAdmitted(_ path: Git.Path) -> Swift.Bool {
            let components = path.components
            guard let last = components.last else { return true }
            let name = Swift.String(last)
            let suffix = `extension`(of: name)
            if suffix == "swift" { return true }
            if Admitted.names.contains(name) { return true }
            if Admitted.root.contains(path) { return true }
            if components.first == ".github", Admitted.yaml.contains(suffix) { return true }
            if name == Admitted.lock, components.count > 2 {
                if components[0] == "Tests" { return true }
                if components[0] == "Sources", components[1].hasSuffix(" Schema") { return true }
            }
            guard Admitted.c.contains(suffix) else { return false }
            return components.count > 2 && components[0] == "Sources" && components[1].hasSuffix(" Shims")
        }
    }
#endif
