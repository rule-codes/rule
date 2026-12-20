public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `platform floor` = Lint.Rule(
        id: "platform floor",
        default: .warning,
        controls: [
            .init(
                id: "platform floor five at 27",
                source: "let package = Package(name: \"Fixture\", platforms: [.macOS(.v27), .iOS(.v27), "
                    + ".tvOS(.v27), .watchOS(.v27), .visionOS(.v27)])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "platform floor missing visionOS",
                source: "let package = Package(name: \"Fixture\", platforms: [.macOS(.v27), .iOS(.v27), "
                    + ".tvOS(.v27), .watchOS(.v27)])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "platform floor lower version",
                source: "let package = Package(name: \"Fixture\", platforms: [.macOS(.v26), .iOS(.v27), "
                    + ".tvOS(.v27), .watchOS(.v27), .visionOS(.v27)])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "platform floor undeclared",
                source: "let package = Package(name: \"Fixture\")",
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
            let reasons: [Swift::String] =
                declared == nil
                ? ["the package must declare `platforms:` with the five Apple platforms at `.v27`."]
                : manifestPlatformFloorPlatforms.compactMap { platform in
                    switch declared?[platform] {
                    case .none: "`.\(platform)(.v27)` is missing from `platforms:`."
                    case .some("v27"): nil
                    case .some(let version): "`.\(platform)` must use `.v27`, not `.\(version)`."
                    }
                }
            let location = source.converter.location(for: package)
            let findings = reasons.map { reason in
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "platform floor",
                    message: "[platform floor] [PACKAGE-PLATFORM-FLOOR]: \(reason)"
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        },
        repair: { source in
            guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description) else { return .unchanged }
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
