#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `platform floor` = Lint.Rule(
            .`platform floor`,
            repair: { source in
                guard manifestIsPackageManifest(source.file.name.id, path: source.path.underlying, text: source.tree.description) else { return .unchanged }
                let visitor = ManifestPlatformFloorVisitor(tree: source.tree)
                let declared = visitor.declared
                guard visitor.unmeasured == nil,
                    let edit = visitor.edit,
                    !manifestPlatformFloorPlatforms.allSatisfy({ declared?[$0] == "v27" })
                else {
                    return visitor.unmeasured.map { .refused(.ambiguousRepair($0)) } ?? .unchanged
                }
                var bytes = Swift::Array(source.tree.description.utf8)
                bytes.replaceSubrange(edit.range, with: edit.text.utf8)
                return .edits([.rewrite(path: source.path, contents: Swift::String(decoding: bytes, as: Swift::UTF8.self))])
            },
            observe: { source, severity in
                guard manifestIsPackageManifest(source.file.name.id, path: source.path.underlying, text: source.tree.description) else {
                    return Lint.Rule.Observation(
                        findings: [],
                        coverage: .measured,
                        applicability: .inapplicable
                    )
                }
                let visitor = ManifestPlatformFloorVisitor(tree: source.tree)
                guard let package = visitor.package else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured)
                }
                if let reason = visitor.unmeasured {
                    return Lint.Rule.Observation(
                        findings: [],
                        coverage: .unmeasured(.unsupportedSourceShape(reason))
                    )
                }
                let declared = visitor.declared
                let definition = Guidance.Rule<Lint.Place>.`platform floor`
                let messages: [Swift::String] =
                    declared == nil
                    ? [definition.message(case: "platforms missing")]
                    : manifestPlatformFloorPlatforms.compactMap { platform in
                        switch declared?[platform] {
                        case .none: definition.message(case: "platform missing", ["platform": platform])
                        case .some("v27"): nil

                        case .some(let version):
                            definition.message(case: "platform version", ["platform": platform, "version": version])
                        }
                    }
                let findings = messages.map { message in
                    source.record(at: package, severity: severity, identifier: "platform floor", message: message)
                }
                return Lint.Rule.Observation(findings: findings, coverage: .measured)
            }
        )
    }

    private func manifestPlatformFloorCanonical(keeping extras: [Swift::String]) -> Swift::String {
        "[\n" + manifestPlatformFloorPlatforms.map { "        .\($0)(.v27),\n" }.joined()
            + extras.map { "        \($0),\n" }.joined() + "    ]"
    }

    private let manifestPlatformFloorPlatforms: [Swift::String] = [
        "macOS", "iOS", "tvOS", "watchOS", "visionOS",
    ]

    internal struct ManifestPlatformFloorVisitor {
        private(set) var package: AbsolutePosition?
        private(set) var declared: [Swift::String: Swift::String]?
        private(set) var unmeasured: Swift::String?
        private(set) var edit: (range: Swift::Range<Swift::Int>, text: Swift::String)?

        init(tree: some SyntaxProtocol) {
            let call = Lint.Syntax.first(
                FunctionCallExprSyntax.self,
                in: tree,
                where: { node in
                    node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Package"
                }
            )
            if let call { read(call) }
        }
    }

    extension ManifestPlatformFloorVisitor {

        private mutating func read(_ node: FunctionCallExprSyntax) {
            package = node.positionAfterSkippingLeadingTrivia
            guard let argument = node.arguments.first(where: { $0.label?.text == "platforms" }) else {
                let anchor =
                    (node.arguments.first(where: { $0.label?.text == "defaultLocalization" })
                    ?? node.arguments.first(where: { $0.label?.text == "name" }))?.expression
                edit = anchor.map { name in
                    (
                        name.endPositionBeforeTrailingTrivia.utf8Offset..<name.endPositionBeforeTrailingTrivia.utf8Offset,
                        ",\n    platforms: " + manifestPlatformFloorCanonical(keeping: [])
                    )
                }
                return
            }
            let range = argument.expression.positionAfterSkippingLeadingTrivia.utf8Offset..<argument.expression.endPositionBeforeTrailingTrivia.utf8Offset
            edit = (range, manifestPlatformFloorCanonical(keeping: []))
            guard let array = argument.expression.as(ArrayExprSyntax.self) else {
                unmeasured = "`platforms:` is not an array literal"
                return
            }
            var platforms: [Swift::String: Swift::String] = [:]
            var extras: [Swift::String] = []
            for element in array.elements {
                guard let call = element.expression.as(FunctionCallExprSyntax.self),
                    let name = call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text,
                    let version = call.arguments.first?.expression.as(MemberAccessExprSyntax.self)?
                        .declName.baseName.text
                else {
                    unmeasured = "a `platforms:` element is not `.platform(.version)`"
                    return
                }
                platforms[name] = version
                if !manifestPlatformFloorPlatforms.contains(name) { extras.append(element.expression.trimmedDescription) }
            }
            edit = (range, manifestPlatformFloorCanonical(keeping: extras))
            declared = platforms
        }
    }
#endif
