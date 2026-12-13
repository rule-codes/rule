internal import Byte
public import Lint
internal import Package_Manager_Model
internal import SwiftSyntax

extension Lint.Rule {
    public static let `bare string dependency` = Lint.Rule(
        id: "bare string dependency",
        default: .error,
        controls: [
            .init(
                id: "bare string dependency manifest string",
                source: "let target = Target.target(name: \"Consumer\", dependencies: [\"Owner\"])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "bare string dependency manifest target",
                source: "let target = Target.target(name: \"Consumer\", "
                    + "dependencies: [.target(name: \"Owner\")])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "bare string dependency versioned manifest typed target",
                source: "let target = Target.target(name: \"Consumer\", "
                    + "dependencies: [.target(name: \"Owner\")])",
                path: "Package@swift-6.4.swift",
                expectation: .clean
            ),
            .init(
                id: "bare string dependency accessor hiding string",
                source: "extension Target.Dependency { static var owner: Self { \"Owner\" } }; "
                    + "let target = Target.target(name: \"Consumer\", dependencies: [.owner])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
        ],
        observe: { source, severity in
            guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description) else {
                return Lint.Rule.Observation(
                    findings: [],
                    coverage: .measured,
                    applicability: .inapplicable
                )
            }
            if let shape = manifestUnmeasurableShape(source.tree) {
                return Lint.Rule.Observation(
                    findings: [],
                    coverage: .unmeasured(.unsupportedSourceShape(shape))
                )
            }
            let visitor = ManifestBareStringDependencyVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            visitor.collectFileScopeBindings(source.tree)
            visitor.walk(source.tree)
            let coverage: Lint.Rule.Coverage =
                visitor.unhandledSourceShape.map {
                    .unmeasured(.unsupportedSourceShape($0))
                } ?? .measured
            return Lint.Rule.Observation(findings: visitor.matches, coverage: coverage)
        }
    )
}

@usableFromInline
internal func manifestIsPackageManifest(
    _ filePath: Swift::String,
    path: Swift::String,
    text: Swift::String
) -> Swift::Bool {
    let components = filePath.split(separator: "/", omittingEmptySubsequences: true)
    guard let filename = components.last else { return false }
    guard !components.dropLast().contains(where: manifestTargetTreeNames.contains) else {
        return false
    }
    guard
        filename == "Package.swift"
            || (filename.hasPrefix("Package@swift-") && filename.hasSuffix(".swift"))
    else { return false }
    guard path.split(separator: "/").filter({ $0 != "." }).count > 1 else { return true }
    return Package.Manifest.recognizes(Swift::Array(utf8: text))
}

internal func manifestUnmeasurableShape(_ tree: SourceFileSyntax) -> Swift::String? {
    guard !tree.hasError else {
        return "the manifest does not parse"
    }
    let counter = ManifestPackageInitializerCounter(viewMode: .sourceAccurate)
    counter.walk(tree)
    return counter.count > 1
        ? "expected at most one Package initializer; found \(counter.count)"
        : nil
}

internal final class ManifestPackageInitializerCounter: SyntaxVisitor {
    var count = 0

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        if node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Package" {
            count += 1
        }
        return .visitChildren
    }
}

private let manifestTargetTreeNames: Swift::Set<Swift::Substring> = ["Sources", "Plugins"]

@usableFromInline
internal let manifestBareStringDependencyMessage: Swift::String =
    "[bare string dependency]: a target dependency must use a typed "
    + "accessor — `.target(name:)` for a same-package target, "
    + "`.product(name:package:)` for a product — never a bare string. "
    + "SwiftPM resolves a bare string as `.byName`, which binds to "
    + "whatever it resolves first."

internal let manifestTargetFactories: Swift::Set<Swift::String> = [
    "target", "testTarget", "executableTarget", "macro", "plugin",
]

internal func manifestBareStringDependencyClassification(
    _ expression: ExprSyntax,
    accessorBodies: [Swift::String: ExprSyntax],
    visited: Swift::Set<Swift::String> = [],
    unhandledSourceShape: inout Swift::String?
) -> (handled: Swift::Bool, isBare: Swift::Bool) {
    if expression.is(StringLiteralExprSyntax.self) {
        return (true, true)
    }

    if let call = expression.as(FunctionCallExprSyntax.self),
        let member = call.calledExpression.as(MemberAccessExprSyntax.self)
    {
        switch member.declName.baseName.text {
        case "byName":
            return (true, true)

        case "target", "product", "plugin":
            return (true, false)

        default:
            break
        }
    }

    if let member = expression.as(MemberAccessExprSyntax.self), member.base == nil {
        let name = member.declName.baseName.text
        guard !visited.contains(name), let body = accessorBodies[name] else {
            unhandledSourceShape =
                unhandledSourceShape ?? "unresolved target dependency accessor '\(name)'"
            return (false, false)
        }
        return manifestBareStringDependencyClassification(
            body,
            accessorBodies: accessorBodies,
            visited: visited.union([name]),
            unhandledSourceShape: &unhandledSourceShape
        )
    }

    unhandledSourceShape =
        unhandledSourceShape
        ?? "unhandled target dependency '\(expression.trimmedDescription)'"
    return (false, false)
}
