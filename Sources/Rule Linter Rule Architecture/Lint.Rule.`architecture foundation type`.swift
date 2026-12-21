public import Lint
internal import Linter_Rule_Scope
internal import Rule_Linter_Rule_Adapter
internal import SwiftSyntax

extension Lint.Rule {
    public static let `architecture foundation type` = Lint.Rule.`architecture foundation type`(
        interfaces: [],
        delegates: false
    )

    public static func `architecture foundation type`(frameworks interfaces: Swift::Set<Swift::String>) -> Lint.Rule {
        .`architecture foundation type`(interfaces: interfaces, delegates: true)
    }

    internal static func `architecture foundation type`(
        interfaces: Swift::Set<Swift::String>,
        delegates: Swift::Bool
    ) -> Lint.Rule {
        Lint.Rule(
            id: "architecture foundation type",
            default: .warning,
            controls: architectureFoundationTypeControls(interfaces: interfaces, delegates: delegates),
            observe: Lint.Rule.measured { source, severity in
                guard
                    !architectureFoundationTypeIsInsideFoundationIntegrationTarget(source.file.name.path)
                else {
                    return []
                }
                guard !Lint.Framework.isGlue(at: Lint.Source.Path(source.file.name.path)) else {
                    return []
                }
                guard !architectureFoundationTypeIsOutsideMainTarget(source.file.name.path) else {
                    return []
                }
                guard !architectureFoundationTypeIsPackageManifest(source.file.name.path) else {
                    return []
                }
                let interface = architectureFoundationTypeImports(interfaces, in: source.tree)
                var positions: [AbsolutePosition] = []
                Lint.Syntax.walk(in: source.tree) { node in
                    if let identifier = node.as(IdentifierTypeSyntax.self) {
                        if !interface, architectureFoundationTypeIsFoundationClassName(identifier.name.text),
                            !(delegates && architectureFoundationTypeIsRequiredDelegateBase(identifier))
                        {
                            positions.append(identifier.positionAfterSkippingLeadingTrivia)
                        }
                    } else if let member = node.as(MemberTypeSyntax.self),
                        let base = member.baseType.as(IdentifierTypeSyntax.self),
                        architectureFoundationTypeModuleFamily.contains(base.name.text)
                    {
                        positions.append(member.positionAfterSkippingLeadingTrivia)
                        return .skipChildren
                    }
                    return .visitChildren
                }
                return positions.map { position in
                    source.record(
                        at: position,
                        severity: severity,
                        identifier: "architecture foundation type",
                        message: architectureFoundationTypeMessage
                    )
                }
            }
        )
    }
}

private func architectureFoundationTypeControls(
    interfaces: Swift::Set<Swift::String>,
    delegates: Swift::Bool
) -> [Lint.Rule.Control] {
    var controls: [Lint.Rule.Control] = [
        .init(
            id: "architecture foundation type qualified use",
            source: "public var payload: Foundation.Data",
            path: "Sources/Architecture Core/QualifiedUse.swift",
            expectation: .findings(1)
        ),
        .init(
            id: "architecture foundation type unqualified short name",
            source: "public var payload: Data",
            path: "Sources/Architecture Core/UnqualifiedShortName.swift",
            expectation: .clean
        ),
        .init(
            id: "architecture foundation type foundation class",
            source: "import Foundation\n\npublic var count: NSNumber",
            path: "Sources/Architecture Core/Count.swift",
            expectation: .findings(1)
        ),
        .init(
            id: "architecture foundation type NSObject subclass conforming to nothing",
            source: "fileprivate final class Bridge: NSObject {}",
            path: "Sources/Architecture Platform/Bridge.swift",
            expectation: .findings(1)
        ),
        .init(
            id: "architecture foundation type public NSObject subclass",
            source: "public final class Bridge: NSObject, Delegate {}",
            path: "Sources/Architecture Platform/Bridge.swift",
            expectation: .findings(1)
        ),
        .init(
            id: "architecture foundation type integration exemption",
            source: "public var payload: Foundation.Data",
            path: "Sources/Architecture Foundation Integration/QualifiedUse.swift",
            expectation: .clean
        ),
        .init(
            id: "architecture foundation type extensions exemption",
            source: "public var payload: Foundation.Data",
            path: "Sources/Foundation Extensions/QualifiedUse.swift",
            expectation: .clean
        ),
        .init(
            id: "architecture foundation type platform glue target",
            source: "public var payload: Foundation.Data",
            path: "Sources/SQLite CloudKit/QualifiedUse.swift",
            expectation: .clean
        ),
        .init(
            id: "architecture foundation type non glue target",
            source: "public var payload: Foundation.Data",
            path: "Sources/SQLite Cloud/QualifiedUse.swift",
            expectation: .findings(1)
        ),
        .init(
            id: "architecture foundation type extensions name is exact",
            source: "public var payload: Foundation.Data",
            path: "Sources/Foundation Extensions Core/QualifiedUse.swift",
            expectation: .findings(1)
        ),
    ]
    if let interface = interfaces.sorted().first {
        controls += [
            .init(
                id: "architecture foundation type interface class in an interface file",
                source: "import \(interface)\n\nfinal class Bridge: NSView {\n    var window: NSWindow?\n}",
                path: "Sources/Architecture \(interface)/Bridge.swift",
                expectation: .clean
            ),
            .init(
                id: "architecture foundation type qualified use in an interface file",
                source: "import \(interface)\n\npublic var payload: Foundation.Data",
                path: "Sources/Architecture \(interface)/Payload.swift",
                expectation: .findings(1)
            ),
        ]
    }
    controls.append(
        .init(
            id: "architecture foundation type private NSObject delegate",
            source: "fileprivate final class Bridge: NSObject, Delegate {}",
            path: "Sources/Architecture Platform/Bridge.swift",
            expectation: delegates ? .clean : .findings(1)
        )
    )
    if delegates {
        controls.append(
            .init(
                id: "architecture foundation type foundation inside a required delegate",
                source: "fileprivate final class Bridge: NSObject, Delegate {\n    var count: NSNumber?\n}",
                path: "Sources/Architecture Platform/Bridge.swift",
                expectation: .findings(1)
            )
        )
    }
    return controls
}

private let architectureFoundationTypeModuleFamily: [Swift::String] = [
    "Foundation",
    "FoundationEssentials",
    "FoundationNetworking",
    "FoundationXML",
]

private func architectureFoundationTypeIsFoundationClassName(
    _ name: Swift::String
) -> Swift::Bool {
    guard name.count > 2, name.hasPrefix("NS") else { return false }
    let remainder = name.dropFirst(2)
    guard let first = remainder.first, first.isUppercase else { return false }
    return remainder.contains { $0.isLowercase }
}

private func architectureFoundationTypeImports(
    _ interfaces: Swift::Set<Swift::String>,
    in tree: SourceFileSyntax
) -> Swift::Bool {
    tree.statements.contains { statement in
        guard let declaration = statement.item.as(ImportDeclSyntax.self), let module = declaration.path.first?.name.text
        else { return false }
        return interfaces.contains(module)
    }
}

private func architectureFoundationTypeIsRequiredDelegateBase(_ node: IdentifierTypeSyntax) -> Swift::Bool {
    guard node.name.text == "NSObject", node.genericArgumentClause == nil,
        let inherited = node.parent?.as(InheritedTypeSyntax.self),
        let list = inherited.parent?.as(InheritedTypeListSyntax.self),
        list.first?.id == inherited.id, list.count > 1,
        let declaration = list.parent?.parent?.as(ClassDeclSyntax.self)
    else { return false }
    return declaration.modifiers.contains { modifier in
        modifier.name.tokenKind == .keyword(.private) || modifier.name.tokenKind == .keyword(.fileprivate)
    }
}

private let architectureFoundationTypeIntegrationTargetSuffix: Swift::String =
    " Foundation Integration"

private func architectureFoundationTypeIsInsideFoundationIntegrationTarget(
    _ filePath: Swift::String
) -> Swift::Bool {
    let components = filePath.split(separator: "/", omittingEmptySubsequences: true)
    guard components.count > 1 else { return false }
    return components.dropLast().contains {
        $0.hasSuffix(architectureFoundationTypeIntegrationTargetSuffix)
            || $0 == architectureFoundationTypeExtensionsTarget
    }
}

private let architectureFoundationTypeExtensionsTarget: Swift::String = "Foundation Extensions"

private let architectureFoundationTypeNonMainTargetRoots: [Swift::String] = [
    "Tests",
    "Experiments",
    "Examples",
]

private func architectureFoundationTypeIsOutsideMainTarget(
    _ filePath: Swift::String
) -> Swift::Bool {
    let components = filePath.split(separator: "/", omittingEmptySubsequences: true)
    guard components.count > 1 else { return false }
    return components.dropLast().contains { component in
        architectureFoundationTypeNonMainTargetRoots.contains(Swift::String(component))
    }
}

private func architectureFoundationTypeIsPackageManifest(
    _ filePath: Swift::String
) -> Swift::Bool {
    guard let filename = filePath.split(separator: "/", omittingEmptySubsequences: true).last
    else { return false }
    if filename == "Package.swift" { return true }
    return filename.hasPrefix("Package@swift-") && filename.hasSuffix(".swift")
}

private let architectureFoundationTypeMessage: Swift::String =
    "[architecture foundation type] [ARCH-LAYER-007]: no package's main target "
    + "may USE Foundation types — Foundation-freedom governs use, not just the "
    + "import statement, and a transitively re-exported Foundation module makes "
    + "its types nameable without any local import for the import rule to see. "
    + "Use rule.codes atoms instead; Foundation-adjacent interop belongs in "
    + "a separately-declared `* Foundation Integration` subtarget, or in "
    + "foundation-extensions' `Foundation Extensions` target."
