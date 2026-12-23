#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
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
            Lint.Rule(.`architecture foundation type`(interfaces: interfaces, delegates: delegates)) { source in
                guard
                    !architectureFoundationTypeIsInsideFoundationIntegrationTarget(source.file.name.id)
                else {
                    return []
                }
                guard (try? Path::Path(validating: source.file.name.id)).map(Lint.Framework.isGlue(at:)) != true else {
                    return []
                }
                guard !architectureFoundationTypeIsOutsideMainTarget(source.file.name.id) else {
                    return []
                }
                guard !architectureFoundationTypeIsPackageManifest(source.file.name.id) else {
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
                return positions.map { Lint.Rule.Site(at: $0) }
            }
        }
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
#endif
