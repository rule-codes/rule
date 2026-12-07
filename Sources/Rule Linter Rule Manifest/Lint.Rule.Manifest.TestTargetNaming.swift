public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `test target naming` = Lint.Rule(
        id: "test target naming",
        default: .warning,
        controls: [
            .init(
                id: "test target naming matching",
                source: "let package = Package(name: \"Fixture\", targets: ["
                    + ".target(name: \"Fixture Core\"), .testTarget(name: \"Fixture Core Tests\")])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "test target naming missing suffix",
                source: "let package = Package(name: \"Fixture\", targets: ["
                    + ".target(name: \"Fixture Core\"), .testTarget(name: \"FixtureCoreTests\")])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "test target naming cross-target integration",
                source: "let package = Package(name: \"Fixture\", targets: ["
                    + ".target(name: \"Fixture Core\"), .testTarget(name: \"Fixture Core Integration Tests\")])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "test target naming no subject",
                source: "let package = Package(name: \"Fixture\", targets: ["
                    + ".target(name: \"Fixture Core\"), .testTarget(name: \"Fixture Tests\")])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "test target naming outside manifest",
                source: "let target = Target.testTarget(name: \"FixtureTests\")",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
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
            let visitor = ManifestTestTargetNamingVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            let subjects = Swift::Set(visitor.targets.map(\.name))
            var seen: Swift::Set<Swift::String> = []
            var findings: [Diagnostic.Record] = []
            for test in visitor.testTargets {
                let reason: Swift::String? =
                    if !test.name.hasSuffix(" Tests") {
                        "`\(test.name)` must be named `<Target> Tests`."
                    } else if !subjects.contains(Swift::String(test.name.dropLast(" Tests".count))),
                        !manifestTestTargetIsCrossTarget(test.name, subjects: subjects)
                    {
                        "`\(test.name)` names no target of this package; a test target tests exactly one target."
                    } else if !seen.insert(test.name).inserted {
                        "`\(test.name)` is declared twice; one test target per target."
                    } else {
                        nil
                    }
                guard let reason else { continue }
                let location = source.converter.location(for: test.position)
                findings.append(
                    Diagnostic.Record(
                        location: Source.Location(
                            fileID: source.file.name.id,
                            filePath: source.file.name.path,
                            line: Text.Line.Number(UInt(location.line)),
                            column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                        ),
                        severity: severity,
                        identifier: "test target naming",
                        message: "[test target naming] [PACKAGE-TEST-TARGET-NAMING]: \(reason)"
                    )
                )
            }
            let coverage: Lint.Rule.Coverage =
                visitor.unnamed
                ? .unmeasured(.unsupportedSourceShape("target name is not a string literal"))
                : .measured
            return Lint.Rule.Observation(findings: findings, coverage: coverage)
        },
        repair: { source in
            guard manifestIsPackageManifest(source.file.name.path, path: source.path.underlying, text: source.tree.description) else {
                return .unchanged
            }
            let visitor = ManifestTestTargetNamingVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            let rewriter = ManifestTestTargetNamingRewriter(
                subjects: visitor.targets.map(\.name),
                tests: Swift::Set(visitor.testTargets.map(\.name))
            )
            let rewritten = rewriter.visit(source.tree)
            guard rewriter.changed else { return .unchanged }
            return .edits([.rewrite(path: source.path, contents: rewritten.description)])
        }
    )
}

/// `text` as a string literal expression; `text` holds no quote or backslash, as a target's name does not.
private func manifestStringLiteral(_ text: Swift::String) -> ExprSyntax {
    ExprSyntax(
        StringLiteralExprSyntax(
            openingQuote: .stringQuoteToken(),
            segments: StringLiteralSegmentListSyntax([.stringSegment(StringSegmentSyntax(content: .stringSegment(text)))]),
            closingQuote: .stringQuoteToken()
        )
    )
}

/// The name a test target spelled without spaces has: `FixtureCoreTests` is `Fixture Core Tests` when the package
/// has the target `Fixture Core` and no other target spells the same without spaces.
internal func manifestTestTargetNamingRenamed(_ name: Swift::String, subjects: [Swift::String]) -> Swift::String? {
    guard !name.hasSuffix(" Tests"), name.hasSuffix("Tests"), !name.contains(" ") else { return nil }
    let joined = name.dropLast("Tests".count)
    let matches = subjects.filter { $0.contains(" ") && $0.split(separator: " ").joined() == joined }
    guard matches.count == 1 else { return nil }
    return matches[0] + " Tests"
}

/// Each test target named as its subject without spaces, renamed `<Subject> Tests`. Its files stay where they are:
/// without a `path:`, the old folder is named, because a repair moves no folder that may hold resources.
internal final class ManifestTestTargetNamingRewriter: SyntaxRewriter {
    let subjects: [Swift::String]
    var tests: Swift::Set<Swift::String>
    var changed: Swift::Bool = false

    init(subjects: [Swift::String], tests: Swift::Set<Swift::String>) {
        self.subjects = subjects
        self.tests = tests
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> ExprSyntax {
        let visited = super.visit(node)
        guard let call = visited.as(FunctionCallExprSyntax.self),
            call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "testTarget",
            case var arguments = Swift::Array(call.arguments),
            let index = arguments.firstIndex(where: { $0.label?.text == "name" }),
            let literal = arguments[index].expression.as(StringLiteralExprSyntax.self),
            let old = manifestStringLiteralText(literal),
            let renamed = manifestTestTargetNamingRenamed(old, subjects: subjects),
            !tests.contains(renamed)
        else { return visited }
        tests.insert(renamed)
        let name = arguments[index]
        arguments[index] = name.with(
            \.expression,
            manifestStringLiteral(renamed)
                .with(\.leadingTrivia, name.expression.leadingTrivia)
                .with(\.trailingTrivia, name.expression.trailingTrivia)
        )
        if !arguments.contains(where: { $0.label?.text == "path" }) {
            // `path:` follows `name:` and `dependencies:` in `testTarget`'s parameter list.
            let after = arguments.lastIndex(where: { $0.label?.text == "dependencies" }) ?? index
            let separator = arguments[after].trailingComma?.trailingTrivia ?? .space
            let path = LabeledExprSyntax(
                leadingTrivia: arguments[after].leadingTrivia,
                label: .identifier("path"),
                colon: .colonToken(trailingTrivia: .space),
                expression: manifestStringLiteral("Tests/" + old),
                trailingComma: arguments[after].trailingComma
            )
            arguments[after] = arguments[after].with(\.trailingComma, .commaToken(trailingTrivia: separator))
            arguments.insert(path, at: after + 1)
        }
        changed = true
        return ExprSyntax(call.with(\.arguments, LabeledExprListSyntax(arguments)))
    }
}

private let manifestSubjectTargetFactories: Swift::Set<Swift::String> = [
    "target", "executableTarget", "macro", "plugin", "systemLibrary", "binaryTarget",
]

internal final class ManifestTestTargetNamingVisitor: SyntaxVisitor {
    struct Declared {
        let name: Swift::String
        let position: AbsolutePosition
    }

    var targets: [Declared] = []
    var testTargets: [Declared] = []
    var unnamed = false

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard let member = node.calledExpression.as(MemberAccessExprSyntax.self) else {
            return .visitChildren
        }
        let factory = member.declName.baseName.text
        let isTest = factory == "testTarget"
        guard isTest || manifestSubjectTargetFactories.contains(factory),
            let argument = node.arguments.first(where: { $0.label?.text == "name" })
        else {
            return .visitChildren
        }
        guard let literal = argument.expression.as(StringLiteralExprSyntax.self),
            let name = manifestStringLiteralText(literal)
        else {
            unnamed = unnamed || isTest
            return .visitChildren
        }
        let declared = Declared(name: name, position: node.positionAfterSkippingLeadingTrivia)
        if isTest {
            testTargets.append(declared)
        } else {
            targets.append(declared)
        }
        return .visitChildren
    }
}

/// Integration, conformance and performance suites exercise several
/// targets together: `<Target> Integration Tests` or `Integration Tests`.
private func manifestTestTargetIsCrossTarget(
    _ name: Swift::String,
    subjects: Swift::Set<Swift::String>
) -> Swift::Bool {
    for kind in ["Integration Tests", "Conformance Tests", "Performance Tests"] {
        if name == kind { return true }
        let suffix = " " + kind
        if name.hasSuffix(suffix), subjects.contains(Swift::String(name.dropLast(suffix.count))) {
            return true
        }
    }
    return false
}
