public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `hoisted name underscore` = Lint.Rule(
        id: "hoisted name underscore",
        default: .warning,
        controls: [
            .init(
                id: "hoisted name underscore inside",
                source: "public protocol __Magnitude_Scalar {}",
                path: "Sources/Hoisted Core/Scalar.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "hoisted name underscore joined",
                source: "public protocol __MagnitudeScalar {}\npublic struct __BufferPosition {}",
                path: "Sources/Hoisted Core/Joined.swift",
                expectation: .clean
            ),
            .init(
                id: "hoisted name underscore not hoisted",
                source: "struct _Storage_Box {}\nlet __value_cache = 0",
                path: "Sources/Hoisted Core/Other.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            hoistedNames(in: source.tree).map { name in
                let text = name.text
                let joined = "__" + text.dropFirst(2).split(separator: "_").joined()
                return Lint.Scope.record(
                    at: name,
                    in: source,
                    severity: severity,
                    identifier: "hoisted name underscore",
                    message: "[hoisted name underscore]: the hoisted name `\(text)` has an underscore after its two leading "
                        + "ones. A hoisted name joins its words: `\(joined)`."
                )
            }
        }
    )
}

private func hoistedNames(in tree: SourceFileSyntax) -> [TokenSyntax] {
    var names: [TokenSyntax] = []
    Lint.Syntax.walk(in: tree) { node in
        let name: TokenSyntax? =
            node.as(StructDeclSyntax.self)?.name ?? node.as(ClassDeclSyntax.self)?.name
            ?? node.as(EnumDeclSyntax.self)?.name ?? node.as(ActorDeclSyntax.self)?.name
            ?? node.as(ProtocolDeclSyntax.self)?.name ?? node.as(TypeAliasDeclSyntax.self)?.name
        if let name, name.text.hasPrefix("__"), name.text.dropFirst(2).contains("_") {
            names.append(name)
        }
        return .visitChildren
    }
    return names
}
