public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `ad hoc box class` = Lint.Rule(
        id: "ad hoc box class",
        default: .warning,
        controls: [
            .init(
                id: "ad hoc box class positive",
                source: "final class Storage {}",
                path: "Controls/AdHocBoxClass/Positive.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "ad hoc box class in tests",
                source: "final class Storage {}",
                path: "Tests/Box Tests/Baseline.swift",
                expectation: .clean
            ),
            .init(
                id: "ad hoc box class unrelated name",
                source: "final class Inventory {}",
                path: "Controls/AdHocBoxClass/UnrelatedName.swift",
                expectation: .clean
            ),
            .init(
                id: "ad hoc box class inherited exemption",
                source: "final class Storage: ManagedBuffer<Int, Int> {}",
                path: "Controls/AdHocBoxClass/InheritedExemption.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if source.file.name.path.split(separator: "/", omittingEmptySubsequences: true).dropLast().contains("Tests") {
                return []
            }
            return Lint.Syntax.collect(ClassDeclSyntax.self, in: source.tree, where: namingBoxClassIsFlagged)
                .map { node in
                    Lint.Scope.record(
                        at: node.name,
                        in: source,
                        severity: severity,
                        identifier: "ad hoc box class",
                        message: namingBoxClassMessage
                    )
                }
        }
    )
}

private let namingBoxClassMessage: Swift::String =
    "[ad hoc box class] [IMPL-107]: ad-hoc `_Box` / `_Storage` reference "
    + "wrapper duplicates the fleet's ownership atoms. Prefer `Reference<T>` "
    + "(shared mutable indirection) or `Owned<T>` (unique-owner indirection) "
    + "from `swift-ownership` so the wrapper's ownership story "
    + "is checked by the type system, not ad-hoc."

private let namingBoxClassFlaggedNames: Swift::Set<Swift::String> = [
    "Box", "Storage", "Wrap", "Wrapper", "Cell",
]

private func namingBoxClassIsFlaggedName(_ name: Swift::String) -> Swift::Bool {
    var trimmed = name
    if trimmed.hasPrefix("_") {
        trimmed.removeFirst()
    }
    return namingBoxClassFlaggedNames.contains(trimmed)
}

private func namingBoxClassIsFlagged(_ node: ClassDeclSyntax) -> Swift::Bool {
    node.inheritanceClause == nil
        && namingBoxClassIsFlaggedName(node.name.text)
        && !namingBoxClassIsCanonicalCoWBacking(node)
}

private func namingBoxClassIsCanonicalCoWBacking(_ node: ClassDeclSyntax) -> Swift::Bool {
    var isFinal = false
    for modifier in node.modifiers {
        if modifier.name.tokenKind == .keyword(.final) {
            isFinal = true
            break
        }
    }
    if !isFinal { return false }
    for element in node.attributes {
        if let attribute = element.as(AttributeSyntax.self) {
            let attributeName = attribute.attributeName.trimmedDescription
            if attributeName == "usableFromInline" {
                return true
            }
        }
    }
    return false
}
