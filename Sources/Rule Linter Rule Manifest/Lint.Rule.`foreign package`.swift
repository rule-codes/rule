public import Lint
internal import Rule
internal import SwiftSyntax

extension Lint.Rule {
    public static let `foreign package` = Lint.Rule.`foreign package`(applies: true, exceptions: Manifest.Foreign.exceptions)

    public static let `foreign package outside the organization` = Lint.Rule.`foreign package`(applies: false, exceptions: [])

    package static func `foreign package`(exceptions: [Manifest.Foreign.Exception]) -> Lint.Rule {
        Lint.Rule.`foreign package`(applies: true, exceptions: exceptions)
    }

    private static func `foreign package`(applies: Swift::Bool, exceptions: [Manifest.Foreign.Exception]) -> Lint.Rule {
        Lint.Rule(
            id: "foreign package",
            default: .error,
            controls: applies ? manifestForeignPackageControls : manifestForeignPackageOutsideControls,
            observe: { source, severity in
                guard applies,
                    manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description)
                else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                let visitor = ManifestForeignPackageVisitor(
                    source: source.file,
                    severity: severity,
                    converter: source.converter,
                    excepted: Swift::Set(exceptions.map(\.dependency))
                )
                visitor.walk(source.tree)
                return Lint.Rule.Observation(findings: visitor.matches, coverage: .measured)
            }
        )
    }
}

private let manifestForeignPackageOutsideControls: [Lint.Rule.Control] = [
    .init(
        id: "foreign package outside the organization",
        source: "let package = Package(name: \"Fixture\", dependencies: ["
            + ".package(url: \"https://github.com/apple/swift-nio.git\", from: \"2.0.0\")])",
        path: "Package.swift",
        expectation: .clean,
        applicability: .inapplicable
    )
]

private let manifestForeignPackageControls: [Lint.Rule.Control] = [
    .init(
        id: "foreign package of another organization",
        source: "let package = Package(name: \"Fixture\", dependencies: ["
            + ".package(url: \"https://github.com/pointfreeco/swift-dependencies.git\", from: \"1.0.0\")])",
        path: "Package.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "foreign package of a temporary exception",
        source: "let package = Package(name: \"Fixture\", dependencies: ["
            + ".package(url: \"https://github.com/apple/swift-crypto.git\", from: \"3.0.0\")])",
        path: "Package.swift",
        expectation: .clean
    ),
    .init(
        id: "foreign package of the toolchain",
        source: "let package = Package(name: \"Fixture\", dependencies: ["
            + ".package(url: \"https://github.com/swiftlang/swift-syntax.git\", \"604.0.0\"..<\"605.0.0\")])",
        path: "Package.swift",
        expectation: .clean
    ),
    .init(
        id: "foreign package of the toolchain beside swift-syntax",
        source: "let package = Package(name: \"Fixture\", dependencies: ["
            + ".package(url: \"https://github.com/swiftlang/swift-testing\", branch: \"main\")])",
        path: "Package.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "foreign package of a fork",
        source: "let package = Package(name: \"Fixture\", dependencies: ["
            + ".package(url: \"https://github.com/rule-forks/pointfreeco-swift-clocks\", branch: \"main\")])",
        path: "Package.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "foreign package over ssh",
        source: "let package = Package(name: \"Fixture\", dependencies: ["
            + ".package(url: \"git@github.com:openai/openai-swift.git\", branch: \"main\")])",
        path: "Package.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "foreign package of the organization",
        source: "let package = Package(name: \"Fixture\", dependencies: ["
            + ".package(url: \"https://github.com/rule-codes/json\", branch: \"main\"), "
            + ".package(url: \"https://github.com/rule-codes/text.git\", branch: \"main\", traits: [\"Byte\"])])",
        path: "Package.swift",
        expectation: .clean
    ),
    .init(
        id: "foreign package by path",
        source: "let package = Package(name: \"testing\", dependencies: [.package(path: \"..\")])",
        path: "Tests/Package.swift",
        expectation: .clean
    ),
    .init(
        id: "foreign package outside a manifest",
        source: "let dependency = Package.Dependency.package(url: \"https://github.com/apple/swift-nio\", branch: \"main\")",
        path: "Sources/Fixture/Fixture.swift",
        expectation: .clean,
        applicability: .inapplicable
    ),
]

@usableFromInline
internal let manifestForeignPackageMessage: Swift::String =
    "[foreign package] [PACKAGE-FOREIGN]: a package of rule-codes names only packages of rule-codes, "
    + "`.package(url: \"https://github.com/rule-codes/<name>\", …)`, and swiftlang/swift-syntax for macros. "
    + "Every other library from outside is given again as a rule-codes package, and nothing in the fleet "
    + "depends on a fork of rule-forks. An outside package that waits for its replacement is a temporary "
    + "exception in `Manifest.Foreign.exceptions`, naming the issue that replaces it."

internal func manifestForeignPackageOwner(_ url: Swift::String) -> Swift::String? {
    Manifest.Foreign.coordinate(url).flatMap { $0.split(separator: "/").first.map(Swift::String.init) }
}

internal func manifestForeignPackageAdmits(_ url: Swift::String, excepted: Swift::Set<Swift::String>) -> Swift::Bool {
    guard let coordinate = Manifest.Foreign.coordinate(url) else { return false }
    return manifestForeignPackageOwner(url) == Rule.organization
        || Manifest.Foreign.admitted.contains(coordinate)
        || excepted.contains(coordinate)
}

internal final class ManifestForeignPackageVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let excepted: Swift::Set<Swift::String>
    var matches: [Diagnostic.Record] = []

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        excepted: Swift::Set<Swift::String>
    ) {
        self.source = source
        self.severity = severity
        self.converter = converter
        self.excepted = excepted
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            member.declName.baseName.text == "package",
            let argument = node.arguments.first(where: { $0.label?.text == "url" }),
            let literal = argument.expression.as(StringLiteralExprSyntax.self),
            let url = manifestStringLiteralText(literal),
            !manifestForeignPackageAdmits(url, excepted: excepted)
        else { return .visitChildren }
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
                identifier: "foreign package",
                message: manifestForeignPackageMessage
            )
        )
        return .visitChildren
    }
}
