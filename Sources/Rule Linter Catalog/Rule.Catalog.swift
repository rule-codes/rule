#if Command
    package import Lint
    package import Lint_Place
    package import Rule

    extension Rule {
        package struct Catalog: Sendable, Equatable {
            package let entries: [Entry]

            package init(_ bundle: [Lint.Rule.Configuration], in repository: Lint.Place.Repository? = nil) {
                self.entries =
                    bundle
                    .filter { $0.mode == .enabled }
                    .map { Entry($0, in: repository) }
                    .sorted { $0.id.underlying < $1.id.underlying }
            }
        }
    }

    extension Rule.Catalog {
        package static let option: Swift::String = "--catalog"

        package func entries(for kind: Rule.Source.Kind?) -> [Entry] {
            guard let kind else { return entries }
            return entries.filter { $0.kinds.contains(kind) }
        }

        package func summary(of bundle: Swift::String, for kind: Rule.Source.Kind? = nil) -> Swift::String {
            guard let kind else { return "bundle \(bundle): \(entries.count) rules" }
            let kept = entries(for: kind)
            return "bundle \(bundle): \(kept.count) of \(entries.count) rules give findings in a \(kind) file; "
                + "the \(kept.count { $0.written.contains(kind) }) written for one come first"
        }

        package func lines(for kind: Rule.Source.Kind? = nil) -> [Swift::String] {
            guard let kind else { return entries.flatMap { Self.lines($0, preferring: nil) } }
            let kept = entries(for: kind)
            let own = kept.filter { $0.written.contains(kind) }
            let other = kept.filter { !$0.written.contains(kind) }
            var lines: [Swift::String] = []
            if !own.isEmpty {
                lines += ["== \(own.count) rules written for a \(kind) file", ""]
                lines += own.flatMap { Self.lines($0, preferring: kind) }
            }
            if !other.isEmpty {
                lines += [
                    "== \(other.count) rules written for another kind of file that give findings in a \(kind) file too",
                    "",
                ]
                lines += other.flatMap { Self.lines($0, preferring: kind) }
            }
            return lines
        }

        package func brief(of bundle: Swift::String, for kinds: [Rule.Source.Kind] = []) -> [Swift::String] {
            let asked = Rule.Source.Kind.allCases.filter { kinds.isEmpty || kinds.contains($0) }
            let kept = entries.filter { $0.applies && !$0.kinds.isDisjoint(with: asked) }
            let written = Swift::Dictionary(grouping: kept) { entry in asked.first(where: entry.written.contains) }
            let elsewhere = entries.count { !$0.applies }
            let files = asked.map { "\($0)" }.joined(separator: " or ")
            var lines = [
                "bundle \(bundle): \(kept.count) of \(entries.count) rules give findings in a \(files) file"
                    + (elsewhere == 0 ? "" : "; \(elsewhere) that do not apply in this repository are left out")
            ]
            for kind in asked {
                guard let own = written[kind] else { continue }
                lines += ["", "== \(own.count) \(lines.count == 1 ? "" : "more ")rules written for a \(kind) file", ""]
                lines += own.map(\.brief)
            }
            if let other = written[nil] {
                lines += ["", "== \(other.count) rules written for another kind of file that give findings in a \(files) file too", ""]
                lines += other.map(\.brief)
            }
            return lines
        }

        private static func lines(_ entry: Entry, preferring kind: Rule.Source.Kind?) -> [Swift::String] {
            let head = "\(entry.id.underlying) (\(entry.severity))" + (entry.citation.map { " \($0)" } ?? "")
            guard entry.applies else {
                return [head, "  not in this repository: the rule is inapplicable to every one of its controls here", ""]
            }
            var lines = [
                head,
                "  in: " + entry.kinds.map { "\($0)" }.sorted().joined(separator: ", "),
                "  rule: "
                    + (entry.statement ?? "not stated: no control of the rule gives a finding to take the sentence from"),
            ]
            if let sees = entry.sees { lines.append("  seen: " + sees) }
            guard let example = entry.examples.first(where: { $0.kind == kind }) ?? entry.examples.first else {
                return lines + ["  passes: no example: the rule has no control that expects a clean result", ""]
            }
            lines.append("  passes, as \(example.path.portable):")
            lines += indented(example.source)
            for path in example.files.keys.sorted() {
                lines.append("  with \(path):")
                lines += indented(example.files[path] ?? "")
            }
            return lines + example.facts.map { "  with \($0)" } + [""]
        }

        private static func indented(_ source: Swift::String) -> [Swift::String] {
            source.split(separator: "\n", omittingEmptySubsequences: false).map { $0.isEmpty ? "" : "      \($0)" }
        }
    }

    extension Rule.Catalog {
        static func kind(of path: Path::Path) -> Rule.Source.Kind {
            let components = path.portable.split(separator: "/", omittingEmptySubsequences: true)
            let name = components.last ?? ""
            return if name == "Package.swift" || (name.hasPrefix("Package@swift-") && name.hasSuffix(".swift")) {
                .manifest
            } else if components.dropLast().contains("Tests") {
                .test
            } else {
                .source
            }
        }

        static func relocating(_ path: Path::Path, to kind: Rule.Source.Kind) -> Path::Path {
            let own = Self.kind(of: path)
            guard own != kind else { return path }
            switch (own, kind) {
            case (_, .manifest): return "Package.swift"
            case (.manifest, .source): return "Sources/Control/Control.swift"
            case (.manifest, .test): return "Tests/Control Tests/Control Tests.swift"

            default:
                let from: Swift::Substring = kind == .test ? "Sources" : "Tests"
                let to: Swift::Substring = kind == .test ? "Tests" : "Sources"
                var components = path.portable.split(separator: "/", omittingEmptySubsequences: true)
                if let index = components.firstIndex(of: from) {
                    components[index] = to
                } else {
                    components.insert(to, at: 0)
                }
                return (try? Path::Path(validating: components.joined(separator: "/"))) ?? path
            }
        }
    }
#endif
