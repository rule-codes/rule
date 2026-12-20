public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `canimport conditional` = Lint.Rule(
        id: "canimport conditional",
        default: .warning,
        controls: [
            .init(
                id: "canimport conditional platform module",
                source: "#if canImport(Linux)\nimport Linux\n#endif",
                path: "Sources/Platform Core/LinuxAvailability.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "canimport conditional c library availability",
                source: "#if canImport(Glibc)\nimport Glibc\n#endif",
                path: "Sources/Platform Core/LibcAvailability.swift",
                expectation: .clean
            ),
            .init(
                id: "canimport conditional inside an os guard",
                source: "#if os(Linux)\n#if canImport(Linux)\nimport Linux\n#endif\n#endif",
                path: "Sources/Platform Core/Guarded.swift",
                expectation: .clean
            ),
            .init(
                id: "canimport conditional os boundary",
                source: "#if os(Linux)\nimport Glibc\n#endif",
                path: "Sources/Platform Core/OperatingSystem.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            PlatformPlatformConditional.matches(
                in: source.tree,
                source: source.file,
                severity: severity,
                converter: source.converter
            )
        }
    )
}

@usableFromInline
internal let platformPlatformConditionalMessage: Swift::String =
    "[canimport conditional] [PATTERN-004a]: platform "
    + "identity check uses `#if canImport(...)` on a platform-prefixed "
    + "module — `canImport` evaluates against module resolution (varies "
    + "by build system); platform identity is what `#if os(...)` is "
    + "for (evaluates against the target triple). Reserve `canImport` "
    + "for module availability: optional feature modules (`SwiftUI`, "
    + "`Combine`, etc.) and the raw C-library trellis "
    + "(`#if canImport(Darwin) || canImport(Glibc) || canImport(Musl)`), "
    + "which is genuine module availability — `os(Linux)` cannot "
    + "distinguish Glibc from Musl. Rule platform-prefixed modules "
    + "(`Apple_Darwin` etc.) are the forbidden shape."

internal let platformPlatformConditionalCLibraryModules: Swift::Set<Swift::String> = [
    "Darwin",
    "Glibc",
    "Musl",
    "Bionic",
    "Android",
    "WASILibc",
    "WinSDK",
    "ucrt",
    "CRT",
]

internal let platformPlatformConditionalPlatformPrefixes: Swift::Set<Swift::String> =
    platformPlatformTokens.union(["Glibc", "Musl", "Bionic", "WinSDK"])

internal func platformPlatformConditionalIsPlatformModuleName(_ name: Swift::String) -> Swift::Bool {
    if platformPlatformConditionalCLibraryModules.contains(name) { return false }
    if platformPlatformConditionalPlatformPrefixes.contains(name) { return true }
    if platformLayerImportForbiddenModules[name] != nil { return true }
    for prefix in platformPlatformConditionalPlatformPrefixes {
        if name.hasPrefix("\(prefix)_") { return true }
    }
    return false
}

internal enum PlatformPlatformConditional {}

extension PlatformPlatformConditional {
    internal static func matches(
        in tree: SourceFileSyntax,
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter
    ) -> [Diagnostic.Record] {
        var matches: [Diagnostic.Record] = []
        Lint.Syntax.walk(in: tree) { node in
            guard let clause = node.as(IfConfigClauseSyntax.self), let condition = clause.condition,
                !isPlatformGuarded(clause)
            else { return .visitChildren }
            for root in platformModules(in: condition) {
                let location = converter.location(for: root.positionAfterSkippingLeadingTrivia)
                matches.append(
                    Diagnostic.Record(
                        location: Source.Location(
                            fileID: source.name.id,
                            filePath: source.name.path,
                            line: Text.Line.Number(UInt(location.line)),
                            column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                        ),
                        severity: severity,
                        identifier: "canimport conditional",
                        message: platformPlatformConditionalMessage
                    )
                )
            }
            return .visitChildren
        }
        return matches
    }

    private static func isPlatformGuarded(_ clause: IfConfigClauseSyntax) -> Swift::Bool {
        func mentionsOS(_ condition: ExprSyntax?) -> Swift::Bool {
            guard let condition else { return false }
            return condition.tokens(viewMode: .sourceAccurate).contains { $0.text == "os" }
        }
        var current = clause.parent
        while let candidate = current {
            if let outer = candidate.as(IfConfigClauseSyntax.self), mentionsOS(outer.condition) { return true }
            current = candidate.parent
        }
        return false
    }

    private static func rootModuleIdentifier(of expression: ExprSyntax) -> TokenSyntax? {
        if let identifier = expression.as(DeclReferenceExprSyntax.self) {
            return identifier.baseName
        }
        if let member = expression.as(MemberAccessExprSyntax.self) {
            guard let base = member.base else { return nil }
            return rootModuleIdentifier(of: base)
        }
        return nil
    }

    private static func platformModules(in expression: ExprSyntax) -> [TokenSyntax] {
        var roots: [TokenSyntax] = []
        if let call = expression.as(FunctionCallExprSyntax.self),
            let callee = call.calledExpression.as(DeclReferenceExprSyntax.self),
            callee.baseName.text == "canImport",
            let argument = call.arguments.first,
            let root = rootModuleIdentifier(of: argument.expression),
            platformPlatformConditionalIsPlatformModuleName(root.text)
        {
            roots.append(root)
        }
        if let sequence = expression.as(SequenceExprSyntax.self) {
            for element in sequence.elements {
                roots += platformModules(in: element)
            }
        }
        if let infix = expression.as(InfixOperatorExprSyntax.self) {
            roots += platformModules(in: infix.leftOperand)
            roots += platformModules(in: infix.rightOperand)
        }
        if let prefix = expression.as(PrefixOperatorExprSyntax.self) {
            roots += platformModules(in: prefix.expression)
        }
        return roots
    }
}
