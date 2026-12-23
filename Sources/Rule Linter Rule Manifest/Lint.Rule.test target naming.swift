#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `test target naming` = Lint.Rule(
            .`test target naming`,
            repair: { source in
                guard manifestIsPackageManifest(source.file.name.id, path: source.path.underlying, text: source.tree.description) else {
                    return .unchanged
                }
                let visitor = ManifestTestTargetNamingVisitor(tree: source.tree)
                let rewriter = ManifestTestTargetNamingRewriter(
                    subjects: visitor.targets.map(\.name),
                    tests: Swift::Set(visitor.testTargets.map(\.name))
                )
                let rewritten = rewriter.visit(source.tree)
                guard rewriter.changed else { return .unchanged }
                return .edits([.rewrite(path: source.path, contents: rewritten.description)])
            },
            observe: { source, severity in
                guard manifestIsPackageManifest(source.file.name.id, path: source.path.underlying, text: source.tree.description) else {
                    return Lint.Rule.Observation(
                        findings: [],
                        coverage: .measured,
                        applicability: .inapplicable
                    )
                }
                let visitor = ManifestTestTargetNamingVisitor(tree: source.tree)
                let subjects = Swift::Set(visitor.targets.map(\.name))
                var seen: Swift::Set<Swift::String> = []
                var findings: [Diagnostic.Record] = []
                for test in visitor.testTargets {
                    let isJourneys = test.name.hasSuffix(" Journeys") && subjects.contains(Swift::String(test.name.dropLast(" Journeys".count)))
                    let broken: Swift::String? =
                        if isJourneys {
                            seen.insert(test.name).inserted ? nil : "declared twice"
                        } else if !test.name.hasSuffix(" Tests") {
                            "suffix"
                        } else if !subjects.contains(Swift::String(test.name.dropLast(" Tests".count))),
                            !manifestTestTargetIsCrossTarget(test.name, subjects: subjects)
                        {
                            "unknown target"
                        } else if !seen.insert(test.name).inserted {
                            "declared twice"
                        } else {
                            nil
                        }
                    guard let broken else { continue }
                    findings.append(
                        source.record(
                            at: test.position,
                            severity: severity,
                            identifier: "test target naming",
                            message: Guidance.Rule<Lint.Place>.`test target naming`.message(case: broken, ["test": test.name])
                        )
                    )
                }
                let coverage: Lint.Rule.Coverage =
                    visitor.unnamed
                    ? .unmeasured(.unsupportedSourceShape("target name is not a string literal"))
                    : .measured
                return Lint.Rule.Observation(findings: findings, coverage: coverage)
            }
        )
    }

    private func manifestStringLiteral(_ text: Swift::String) -> ExprSyntax {
        ExprSyntax(
            StringLiteralExprSyntax(
                openingQuote: .stringQuoteToken(),
                segments: StringLiteralSegmentListSyntax([.stringSegment(StringSegmentSyntax(content: .stringSegment(text)))]),
                closingQuote: .stringQuoteToken()
            )
        )
    }

    internal func manifestTestTargetNamingRenamed(_ name: Swift::String, subjects: [Swift::String]) -> Swift::String? {
        guard !name.hasSuffix(" Tests"), name.hasSuffix("Tests"), !name.contains(" ") else { return nil }
        let joined = name.dropLast("Tests".count)
        let matches = subjects.filter { $0.contains(" ") && $0.split(separator: " ").joined() == joined }
        guard matches.count == 1 else { return nil }
        return matches[0] + " Tests"
    }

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

    internal let manifestSubjectTargetFactories: Swift::Set<Swift::String> = [
        "target", "executableTarget", "macro", "plugin", "systemLibrary", "binaryTarget",
    ]

    private func manifestTestTargetIsCrossTarget(
        _ name: Swift::String,
        subjects: Swift::Set<Swift::String>
    ) -> Swift::Bool {
        for kind in ["Integration Tests", "Conformance Tests", "Performance Tests", "Live Tests"] {
            if name == kind { return kind != "Live Tests" }
            let suffix = " " + kind
            if name.hasSuffix(suffix), subjects.contains(Swift::String(name.dropLast(suffix.count))) {
                return true
            }
        }
        return false
    }
#endif
