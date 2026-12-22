public import Lint
public import Rule
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `standard type path` = Lint.Rule.`standard type path`(in: nil, standing: .init())

    public static func `standard type path`(
        in repository: Rule::Rule.Repository.Coordinate?,
        standing: Rule::Rule.Repository.Standing
    ) -> Lint.Rule {
        let path = repository.flatMap { repository in
            standing.kind == Rule::Rule.Kind.standard.name
                ? standing.namespaces.map { `Standard Type Path`(package: repository.name, namespaces: $0, neighbours: standing.neighbours) }
                : nil
        }
        return Lint.Rule(
            id: "standard type path",
            default: .warning,
            controls: standardTypePathControls(path),
            observe: { source, severity in
                guard let path, let target = Manifest.target(ofPath: source.file.name.path),
                    let expected = path.expected(target: target)
                else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                var scan = `Standard Type Path`.Scan(expected: expected, neighbours: path.neighbours)
                scan.scan(source.tree)
                let spelled = standardTypePathSpelled(expected)
                let findings = scan.findings.map { finding in
                    source.record(
                        at: finding.anchor,
                        severity: severity,
                        identifier: "standard type path",
                        message: "[standard type path]: a standard's type path follows its package name. A word nests only "
                            + "where the words up to it name a repository of the fleet; the words after the last such point "
                            + "join into one name, two numbers with a hyphen between them. `\(path.package)` declares `\(standardTypePathSpelled(finding.path))`, but "
                            + "its path is `\(spelled)`; declare the standard's types under `\(spelled)`."
                    )
                }
                return Lint.Rule.Observation(findings: findings, coverage: .measured)
            }
        )
    }
}

internal struct `Standard Type Path`: Swift.Sendable {
    let package: Swift::String
    let words: [Swift::String]
    let namespaces: Swift::Set<Swift::String>
    let neighbours: Swift::Set<Swift::String>

    init(package: Swift::String, namespaces: Swift::Set<Swift::String>, neighbours: Swift::Set<Swift::String> = []) {
        let name = package.lowercased()
        self.package = package
        self.words = (name.hasPrefix("swift-") ? Swift::String(name.dropFirst(6)) : name)
            .split(separator: "-")
            .map(Swift::String.init)
        self.namespaces = Swift::Set(namespaces.map { $0.lowercased() })
        self.neighbours = Swift::Set(neighbours.map { $0.lowercased().filter { $0 != "-" } })
    }
}

internal func standardTypePathSpelled(_ path: [Swift::String]) -> Swift::String {
    path.map { segment in
        segment.first.map { ("0"..."9").contains($0) } == true ? "`\(segment)`" : segment
    }
    .joined(separator: ".")
}

internal func standardTypePathControls(_ path: `Standard Type Path`?) -> [Lint.Rule.Control] {
    let words = path?.words ?? ["iso", "9945"]
    let target = words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    guard let path, let expected = path.expected(target: target) else {
        return [
            .init(
                id: "standard type path outside a standard",
                source: "extension Zebra.Quagga {}",
                path: "Sources/\(target)/Zebra.Quagga.swift",
                expectation: .clean,
                applicability: .inapplicable
            )
        ]
    }
    let spelled = standardTypePathSpelled(expected)
    var controls: [Lint.Rule.Control] = [
        .init(
            id: "standard type path follows the package name",
            source: "extension \(spelled) { public struct Zebra {} }",
            path: "Sources/\(target)/\(spelled.filter { $0 != "`" }).Zebra.swift",
            expectation: .clean
        )
    ]
    if expected.count > 1 {
        controls.append(
            .init(
                id: "standard type path nests where no repository is",
                source: "extension \(standardTypePathSpelled([expected[0]])) { public enum Quagga {} }",
                path: "Sources/\(target)/\(expected[0]).Quagga.swift",
                expectation: .findings(1)
            )
        )
    }
    return controls
}

internal func standardTypePathOf(_ type: TypeSyntax) -> [Swift::String]? {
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

extension `Standard Type Path` {

    func expected(target: Swift::String) -> [Swift::String]? {
        let spelled = target.split(whereSeparator: { $0 == " " || $0 == "-" }).map(Swift::String.init)
        guard spelled.map({ $0.lowercased() }) == words else { return nil }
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
}
