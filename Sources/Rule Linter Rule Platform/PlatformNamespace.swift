internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

internal enum PlatformNamespace {}

extension PlatformNamespace {
    internal static func matches(
        in tree: SourceFileSyntax,
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter
    ) -> [Diagnostic.Record] {
        var matches: [Diagnostic.Record] = []
        Lint.Syntax.walk(in: tree) { node in
            if let found = root(node) {
                let location = converter.location(for: found.node.positionAfterSkippingLeadingTrivia)
                matches.append(
                    Diagnostic.Record(
                        location: Source.Location(
                            fileID: source.name.id,
                            filePath: source.name.path,
                            line: Text.Line.Number(UInt(location.line)),
                            column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                        ),
                        severity: severity,
                        identifier: "platform namespace",
                        message: "[platform namespace]: only platform code names a platform namespace. "
                            + "`\(found.name).Kernel` is named in a repository that is neither a platform package "
                            + "nor the holder of the role kernel; write `Kernel`, also inside `#if os(...)`. "
                            + "Where `Kernel` lacks the call, add it to the kernel package."
                    )
                )
            }
            return .visitChildren
        }
        return matches
    }

    private static func root(_ node: Syntax) -> (name: Swift::String, node: Syntax)? {
        if let node = node.as(MemberAccessExprSyntax.self), node.declName.baseName.text == "Kernel",
            let base = node.base?.as(DeclReferenceExprSyntax.self),
            platformNamespaceRoots.contains(base.baseName.text)
        {
            return (base.baseName.text, Syntax(base))
        }
        if let node = node.as(MemberTypeSyntax.self), node.name.text == "Kernel",
            let base = node.baseType.as(IdentifierTypeSyntax.self),
            platformNamespaceRoots.contains(base.name.text)
        {
            return (base.name.text, Syntax(base))
        }
        return nil
    }
}
