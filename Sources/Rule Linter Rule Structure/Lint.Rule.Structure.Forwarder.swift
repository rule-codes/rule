public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// An old name kept as a forwarder: a declaration marked `@available(*, deprecated, renamed: …)` or
    /// `@available(*, deprecated, message: "rewrite: …")`.
    ///
    /// A package that renames keeps the old name for one landing, so that the packages that use it still build
    /// and `rule codes rename` rewrites their uses from the compiler's warnings. After that landing nothing uses
    /// the forwarder, and it is deleted. Every forwarder is a finding until then: the count says how many
    /// renames still wait for their landing.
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
            let visitor = ForwarderVisitor(source: source.file, severity: severity, converter: source.converter)
            visitor.walk(source.tree)
            return visitor.matches
        }
    )
}

@usableFromInline
internal let forwarderMessage: Swift::String =
    "[forwarder]: this declaration keeps an old name for one landing. Build the packages that use this one, "
    + "apply the compiler's warnings to them with `rule codes rename --log <build output> <checkouts>`, "
    + "and delete the forwarder when a build of them warns nowhere."

internal final class ForwarderVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    var matches: [Diagnostic.Record] = []

    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        self.source = source
        self.severity = severity
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: AttributeSyntax) -> SyntaxVisitorContinueKind {
        guard node.attributeName.trimmedDescription == "available",
            case .availability(let arguments)? = node.arguments
        else { return .skipChildren }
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
        guard deprecated, forwards else { return .skipChildren }
        let location = converter.location(for: node.positionAfterSkippingLeadingTrivia)
        matches.append(
            Diagnostic.Record(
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
        )
        return .skipChildren
    }
}
