public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// C2, C3: a client contract, an `@Interface` struct named `Client` or `…Client`, takes no principal (a user, a
    /// maker, a session) as a parameter, and nothing it takes, gives or throws lacks a coder: no closure, no file
    /// address, no `any Error` (an untyped `throws` included). Not judged here: a struct of closures crossing it,
    /// which the router's coders will refuse once they check it.
    public static let `client contract` = Lint.Rule(
        id: "client contract",
        default: .warning,
        controls: [
            .init(
                id: "client contract principal parameter",
                source: "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                    + "        func answers(maker: Maker.ID) async throws(Failure) -> [Answer]\n    }\n}",
                path: "Sources/Census/Census.Survey.Client.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "client contract closure and untyped throws",
                source: "@Interface\npublic struct SurveyClient: SurveyClient.Interface {\n    public protocol Interface {\n"
                    + "        func export(to file: URL, progress: @Sendable (Double) -> Void) async throws\n    }\n}",
                path: "Sources/Census/Census.SurveyClient.swift",
                expectation: .findings(3)
            ),
            .init(
                id: "client contract values only",
                source: "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                    + "        func answers(question: Question.ID) async throws(Failure) -> [Answer]\n    }\n}",
                path: "Sources/Census/Census.Survey.Client.swift",
                expectation: .clean
            ),
            .init(
                id: "client contract user that is not the asker",
                source: "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                    + "        func repositories(user: GitHub.Login) async throws(Failure) -> [Repository]\n    }\n}",
                path: "Sources/Census/Census.Client.swift",
                expectation: .clean
            ),
            .init(
                id: "client contract internal store contract",
                source: "@Interface\npublic struct Store: Store.Interface {\n    public protocol Interface {\n"
                    + "        func answers(maker: Maker.ID) async throws -> [Answer]\n    }\n}",
                path: "Sources/Census/Census.Survey.Store.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = ProductClientContractVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            return visitor.findings.map { finding in
                let location = source.converter.location(for: finding.position)
                return Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "client contract",
                    message: "[client contract] [C2]: a client contract takes no principal, and everything it takes, "
                        + "gives or throws has a coder. " + finding.message
                )
            }
        }
    )
}

/// Parameter names that name who is asking. `user` is not one: a contract may ask about a user who is not the asker
/// (`repositories(user: GitHub.Login)`), and a `User` type is still read as a principal.
internal let productPrincipalNames: Swift::Set<Swift::String> = ["principal", "maker", "session", "asker"]

/// Whether a written type names a principal: `User`, `Maker.ID`, `Session`.
internal func productNamesPrincipal(_ type: Swift::String) -> Swift::Bool {
    let components = type.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "_" }).map(Swift::String.init)
    let principals: Swift::Set<Swift::String> = ["Principal", "User", "Maker", "Session"]
    return components.first.map(principals.contains) ?? false
}

/// Why a value of `type` has no coder, or `nil` when it may cross.
internal func productCoderless(_ type: TypeSyntax) -> Swift::String? {
    let walker = ProductCoderlessWalker(viewMode: .sourceAccurate)
    walker.walk(type)
    return walker.reason
}
