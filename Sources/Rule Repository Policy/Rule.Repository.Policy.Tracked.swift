public import Rule

extension Rule.Repository.Policy {
    public enum Tracked {}
}

extension Rule.Repository.Policy.Tracked {
    public static func isLibrary(_ class: Swift.String) -> Swift.Bool {
        guard let kind = Rule.Kind(name: `class`) else { return false }
        return kind != .control
    }

    public static func findings(in tracked: [Swift.String], class: Swift.String) -> [Swift.String] {
        guard isLibrary(`class`) else { return [] }
        return tracked.filter { !isAdmitted($0) }.sorted()
    }

    public static func counts(of findings: [Swift.String]) -> [Swift.String: Swift.Int] {
        var counts: [Swift.String: Swift.Int] = [:]
        for path in findings { counts[kind(of: path), default: 0] += 1 }
        return counts
    }

    // swift-linter:disable:next raw concept
    // REASON: a tracked entry as the git index lists it, only classified; git admits names with control characters, which File.Path refuses, and such a file must still be counted.
    public static func kind(of path: Swift.String) -> Swift.String {
        let components = path.split(separator: "/", omittingEmptySubsequences: true)
        let name = components.last.map(Swift.String.init) ?? path
        if Admitted.c.contains(`extension`(of: name)) { return "C outside a Shims target" }
        if components.contains(where: { $0 == "__Snapshots__" }) { return "snapshot" }
        if components.dropLast().contains(where: { $0.hasSuffix(".docc") }) { return "DocC catalog" }
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return name }
        let suffix = Swift.String(name[name.index(after: dot)...]).lowercased()
        return suffix == "md" ? name : "*." + suffix
    }

    // swift-linter:disable:next raw concept
    // REASON: a tracked entry as the git index lists it, only quoted back; git admits names with control characters, which File.Path refuses, and such a file must still be reported.
    public static func message(_ path: Swift.String, class: Swift.String) -> Swift.String {
        "`\(path)` (\(kind(of: path))) is a kind of file a library does not track; this repository's class is \(`class`). "
            + "A library tracks Swift, README.md, LICENSE.md, LICENSE-COMMERCIAL.md, .gitignore, .spi.yml and YAML under "
            + ".github, and C, headers and module maps only in a target named … Shims. Remove it, or fold what it holds into Swift."
    }

    static func `extension`(of name: Swift.String) -> Swift.String {
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return "" }
        return Swift.String(name[name.index(after: dot)...]).lowercased()
    }

    static func isAdmitted(_ path: Swift.String) -> Swift.Bool {
        let components = path.split(separator: "/", omittingEmptySubsequences: true)
        guard let last = components.last else { return true }
        let name = Swift.String(last)
        let suffix = `extension`(of: name)
        if suffix == "swift" { return true }
        if Admitted.names.contains(name) { return true }
        if Admitted.root.contains(path) { return true }
        if components.first == ".github", Admitted.yaml.contains(suffix) { return true }
        guard Admitted.c.contains(suffix) else { return false }
        return components.count > 2 && components[0] == "Sources" && components[1].hasSuffix(" Shims")
    }
}
