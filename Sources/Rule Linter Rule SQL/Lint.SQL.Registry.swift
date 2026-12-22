package import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax

extension Lint.SQL {

    package struct Registry: Sendable {

        package let exceptions: Lint.SQL.Exceptions

        package init(exceptions: Lint.SQL.Exceptions) {
            self.exceptions = exceptions
        }
    }
}

extension Lint.SQL.Registry {

    package func sites(in source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
        (source.path.underlying == "Package.swift" ? registry(in: source) : []) + unlisted(in: source)
    }

    func unlisted(in source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
        let file = source.path.underlying
        let listed = exceptions.entries(in: file)
        var order: [Swift::String] = []
        var groups: [Swift::String: [Syntax]] = [:]
        for site in Visitor.sites(in: source.tree) {
            let declaration = Lint.Scope.Declaration.identity(of: site)
            if groups[declaration] == nil { order.append(declaration) }
            groups[declaration, default: []].append(site)
        }
        var sites: [Lint.Rule.Site] = []
        let entries = Swift::Dictionary(listed.map { ($0.declaration, $0) }, uniquingKeysWith: { first, _ in first })
        for declaration in order {
            let group = groups[declaration] ?? []
            guard let entry = entries[declaration] else {
                sites += group.map { site in
                    Lint.Rule.Site(
                        site,
                        found: "`#sql` in `\(declaration)` of `\(file)` is not listed.",
                        fix: "express it with the query builders, move it into the `… Schema` target, or list it as "
                            + "`.init(file: \"\(file)\", declaration: \"\(declaration)\", reason: \"…\")`."
                    )
                }
                continue
            }
            if entry.sites != Swift::UInt(group.count), let first = group.first {
                sites.append(
                    Lint.Rule.Site(
                        first,
                        found: "\(entry.label) is listed with \(entry.sites) `#sql` site(s) but has \(group.count).",
                        fix: "set `sites: \(group.count)` after checking each site's reason, or remove the extra sites."
                    )
                )
            }
        }
        for entry in listed where groups[entry.declaration] == nil {
            sites.append(
                Lint.Rule.Site(
                    source.tree,
                    found: "stale entry: \(entry.label) is listed, but that declaration has no `#sql` in this file.",
                    fix: "remove the entry, or correct its declaration to the identity this rule reports."
                )
            )
        }
        return sites
    }

    func registry(in source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
        let root = Lint.Rule.Scope.File.root(of: source)
        var sites: [Lint.Rule.Site] = []
        var seen: Swift::Set<Swift::String> = []
        for entry in exceptions.entries {
            for problem in Self.problems(of: entry, root: root, seen: &seen) {
                sites.append(Lint.Rule.Site(source.tree, found: "\(entry.label): \(problem.found)", fix: problem.fix))
            }
        }
        return sites
    }

    package static func problems(
        of entry: Lint.SQL.Exception,
        root: Swift::String?,
        seen: inout Swift::Set<Swift::String>
    ) -> [(found: Swift::String, fix: Swift::String)] {
        var problems: [(found: Swift::String, fix: Swift::String)] = []
        let key = entry.file + "\u{0}" + entry.declaration
        if !seen.insert(key).inserted {
            problems.append(("listed more than once.", "keep one entry and set `sites:`."))
        }
        let reason = Self.trimmed(entry.reason)
        if reason.isEmpty {
            problems.append(("the reason is empty.", "say in one line why the query builders cannot express it."))
        }
        if entry.reason.contains(where: { $0.isNewline }) {
            problems.append(("the reason spans more than one line.", "state it in one line."))
        }
        if Self.missing(reason), !Self.linked(reason) {
            problems.append(
                (
                    "the reason names a missing API but carries no `rule-codes/sql#<n>` reference.",
                    "file or find the issue in rule-codes/sql and cite it in the reason."
                )
            )
        }
        if entry.sites < 1 {
            problems.append(("`sites` is \(entry.sites).", "list the number of `#sql` sites (at least 1)."))
        }
        if Lint.Scope.Target.named(Lint.Source.Path(entry.file), suffix: " Schema") {
            problems.append(
                ("stale entry: the file is in a `… Schema` target, where `#sql` needs no listing.", "remove the entry.")
            )
        }
        if let root, !Lint.Rule.Scope.File.isFile(root + "/" + entry.file) {
            problems.append(
                (
                    "stale entry: the file does not exist.",
                    "remove the entry or correct its path (relative to the package root)."
                )
            )
        }
        return problems
    }

    package static func missing(_ reason: Swift::String) -> Swift::Bool {
        let words = reason.lowercased().split(whereSeparator: { !($0.isASCII && $0.isLetter) })
        return words.contains("missing") || words.contains("lacks")
    }

    package static func linked(_ reason: Swift::String) -> Swift::Bool {
        let marker = "rule-codes/sql#"
        var remainder = reason[...]
        while let range = remainder.range(of: marker) {
            let after = remainder[range.upperBound...]
            if let first = after.first, first.isASCII, first.isNumber {
                return true
            }
            remainder = after
        }
        return false
    }
}

extension Lint.SQL.Registry {
    static func trimmed(_ text: Swift::String) -> Swift::String {
        var slice = text[...]
        while let first = slice.first, first.isWhitespace { slice = slice.dropFirst() }
        while let last = slice.last, last.isWhitespace { slice = slice.dropLast() }
        return Swift::String(slice)
    }
}
