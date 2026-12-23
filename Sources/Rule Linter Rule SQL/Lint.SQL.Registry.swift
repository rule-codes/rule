#if Command
    package import Lint
    package import Lint_Place
    internal import Lint_Rule_Scope
    internal import Product_Macro
    internal import SwiftSyntax

    extension Lint.SQL {

        @Memberwise
        package struct Registry: Sendable {

            package let exceptions: Lint.SQL.Exceptions
        }
    }

    extension Lint.SQL.Registry {

        package func sites(in source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
            (source.path.portable == "Package.swift" ? registry(in: source) : []) + unlisted(in: source)
        }

        func unlisted(in source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
            let file = source.path.portable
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
                        Lint.Rule.Site(site, case: "not listed", ["declaration": declaration, "file": file])
                    }
                    continue
                }
                if entry.sites != Swift::UInt(group.count), let first = group.first {
                    sites.append(
                        Lint.Rule.Site(
                            first,
                            case: "site count",
                            ["label": entry.label, "listed": "\(entry.sites)", "count": "\(group.count)"]
                        )
                    )
                }
            }
            for entry in listed where groups[entry.declaration] == nil {
                sites.append(
                    Lint.Rule.Site(
                        source.tree,
                        case: "no sql in declaration",
                        ["label": entry.label]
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
                    let values = ["label": entry.label, "sites": "\(entry.sites)"]
                    sites.append(Lint.Rule.Site(source.tree, case: problem, values))
                }
            }
            return sites
        }

        package static func problems(
            of entry: Lint.SQL.Exception,
            root: Swift::String?,
            seen: inout Swift::Set<Swift::String>
        ) -> [Swift::String] {
            var problems: [Swift::String] = []
            let key = entry.file + "\u{0}" + entry.declaration
            if !seen.insert(key).inserted { problems.append("listed twice") }
            let reason = Self.trimmed(entry.reason)
            if reason.isEmpty { problems.append("empty reason") }
            if entry.reason.contains(where: { $0.isNewline }) { problems.append("long reason") }
            if Self.missing(reason), !Self.linked(reason) { problems.append("unlinked missing API") }
            if entry.sites < 1 { problems.append("no sites") }
            if let file = try? Path::Path(validating: entry.file), Lint.Scope.Target.named(file, suffix: " Schema") { problems.append("schema file") }
            if let root, !Lint.Rule.Scope.File.isFile(root + "/" + entry.file) { problems.append("missing file") }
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
#endif
