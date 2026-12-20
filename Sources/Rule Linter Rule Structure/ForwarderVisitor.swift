public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let forwarder = Lint.Rule(
        id: "forwarder",
        default: .warning,
        controls: [
            .init(
                id: "forwarder renamed",
                source: "@available(*, deprecated, renamed: \"modify(_:)\") public func withUnique() {}",
                path: "Sources/Forwarder Core/Renamed.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "forwarder rewrite",
                source: "@available(*, deprecated, message: \"rewrite: remove(from: .front)\") public func removeFront() {}",
                path: "Sources/Forwarder Core/Rewrite.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "forwarder deprecated with another message",
                source: "@available(*, deprecated, message: \"use the typed form\") public func old() {}",
                path: "Sources/Forwarder Core/Deprecated.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            ForwarderVisitor(source: source.file, severity: severity, converter: source.converter)
                .matches(in: source.tree)
        }
    )
}

@usableFromInline
internal let forwarderMessage: Swift::String =
    "[forwarder]: this declaration keeps an old name for one landing. Build the packages that use this one, "
    + "apply the compiler's warnings to them with `rule codes rename --log <build output> <checkouts>`, "
    + "and delete the forwarder when a build of them warns nowhere."

internal struct ForwarderVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
}

extension ForwarderVisitor {

    func matches(in tree: some SyntaxProtocol) -> [Diagnostic.Record] {
        var matches: [Diagnostic.Record] = []
        Lint.Syntax.walk(in: tree) { node in
            guard let attribute = node.as(AttributeSyntax.self) else { return .visitChildren }
            if let match = match(attribute) { matches.append(match) }
            return .skipChildren
        }
        return matches
    }

    private func match(_ node: AttributeSyntax) -> Diagnostic.Record? {
        guard node.attributeName.trimmedDescription == "available",
            case .availability(let arguments)? = node.arguments
        else { return nil }
        var deprecated = false
        var forwards = false
        for argument in arguments {
            switch argument.argument {
            case .token(let token):
                if token.text == "deprecated" { deprecated = true }

            case .availabilityLabeledArgument(let labeled):
                if labeled.label.text == "renamed" { forwards = true }
                if labeled.label.text == "message",
                    labeled.value.trimmedDescription.hasPrefix("\"rewrite: ")
                {
                    forwards = true
                }

            default:
                break
            }
        }
        guard deprecated, forwards else { return nil }
        let location = converter.location(for: node.positionAfterSkippingLeadingTrivia)
        return Diagnostic.Record(
            location: Source.Location(
                fileID: source.name.id,
                filePath: source.name.path,
                line: Text.Line.Number(UInt(location.line)),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
            ),
            severity: severity,
            identifier: "forwarder",
            message: forwarderMessage
        )
    }
}
