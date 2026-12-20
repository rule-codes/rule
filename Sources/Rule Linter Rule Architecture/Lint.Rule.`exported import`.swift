public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `exported import` = Lint.Rule(
        id: "exported import",
        default: .warning,
        controls: [
            .init(
                id: "exported import re-export",
                source: "@_exported public import Owner",
                path: "Sources/Architecture Consumer/Consumer.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "exported import exports file",
                source: "@_exported public import Owner",
                path: "Sources/Architecture Consumer/exports.swift",
                expectation: .clean
            ),
            .init(
                id: "exported import exports file near miss",
                source: "@_exported import Owner\n@_exported public import struct Owner.Value",
                path: "Sources/Architecture Consumer/exports.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "exported import exports-like file name",
                source: "@_exported public import Owner",
                path: "Sources/Architecture Consumer/Owner exports.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "exported import plain",
                source: "public import Owner",
                path: "Sources/Architecture Consumer/Consumer.swift",
                expectation: .clean
            ),
            .init(
                id: "exported import test",
                source: "@_exported import Owner",
                path: "Tests/Architecture Consumer Tests/exports.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let path = source.file.name.path
            guard path.hasPrefix("Sources/") || path.contains("/Sources/") else {
                return []
            }
            let exportsFile = architectureExportedImportIsTargetExportsFile(path)
            return Lint.Syntax.collect(ImportDeclSyntax.self, in: source.tree).flatMap { node -> [Diagnostic.Record] in
                if exportsFile, node.importKindSpecifier == nil,
                    node.modifiers.contains(where: { $0.name.tokenKind == .keyword(.public) })
                {
                    return []
                }
                return node.attributes.compactMap { element -> Diagnostic.Record? in
                    guard let attribute = element.as(AttributeSyntax.self),
                        attribute.attributeName.trimmedDescription == "_exported"
                    else { return nil }
                    return source.record(
                        at: attribute.positionAfterSkippingLeadingTrivia,
                        severity: severity,
                        identifier: "exported import",
                        message: architectureExportedImportMessage
                    )
                }
            }
        }
    )
}

@usableFromInline
internal let architectureExportedImportMessage: Swift::String =
    "[exported import] [SOURCE-EXPORTED-IMPORT]: `@_exported` re-exports a module "
    + "to every consumer and hides the real dependency edge; consumers import "
    + "what they use. The one admitted re-export is a whole-module "
    + "`@_exported public import` in a target's own `Sources/<Target>/exports.swift`."

internal func architectureExportedImportIsTargetExportsFile(_ path: Swift::String) -> Swift::Bool {
    let components = path.split(separator: "/", omittingEmptySubsequences: true)
    return components.last == "exports.swift"
        && components.dropLast(2).last == "Sources"
}
