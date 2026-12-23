#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `standard type path` = Lint.Rule(.`standard type path`) { source in
            guard let repository = source.place.repository, let target = source.place.target else { return nil }
            let expected = `Standard Type Path`.expected(target: target, in: repository)
            var scan = `Standard Type Path`.Scan(expected: expected, neighbours: repository.neighbours)
            scan.scan(source.tree)
            let spelled = `Standard Type Path`.spelled(expected)
            return scan.findings.map { finding in
                Lint.Rule.Site(
                    finding.anchor,
                    here: "`\(repository.name)` declares `\(`Standard Type Path`.spelled(finding.path))`, but "
                        + "its path is `\(spelled)`; declare the standard's types under `\(spelled)`."
                )
            }
        }
    }

    internal enum `Standard Type Path` {}

    extension `Standard Type Path` {
        static func expected(target: Swift::String, in repository: Lint.Place.Repository) -> [Swift::String] {
            let words = repository.words
            let namespaces = Swift::Set((repository.namespaces ?? []).map { $0.lowercased() })
            let spelled = target.split(whereSeparator: { $0 == " " || $0 == "-" }).map(Swift::String.init)
            var segments: [Swift::String] = []
            var current = ""
            for (index, word) in spelled.enumerated() {
                if current.last?.isNumber == true, word.first?.isNumber == true { current += "-" }
                current += word
                if index != spelled.indices.last, namespaces.contains(words.prefix(index + 1).joined(separator: "-")) {
                    segments.append(current)
                    current = ""
                }
            }
            segments.append(current)
            return segments
        }

        static func spelled(_ path: [Swift::String]) -> Swift::String {
            path.map { segment in
                segment.first.map { ("0"..."9").contains($0) } == true ? "`\(segment)`" : segment
            }
            .joined(separator: ".")
        }

        static func path(of type: TypeSyntax) -> [Swift::String]? {
            var path: [Swift::String] = []
            var current: TypeSyntax? = type
            while let node = current {
                if let member = node.as(MemberTypeSyntax.self) {
                    path.insert(member.name.text.filter { $0 != "`" }, at: 0)
                    current = member.baseType
                } else if let identifier = node.as(IdentifierTypeSyntax.self) {
                    path.insert(identifier.name.text.filter { $0 != "`" }, at: 0)
                    current = nil
                } else {
                    return nil
                }
            }
            return path
        }
    }
#endif
