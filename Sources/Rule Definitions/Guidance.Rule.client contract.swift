#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `client contract`: Self {
            Self(
                "client contract",
                statement: "a client contract takes no principal, and everything it takes, gives or throws has a coder.",
                reason: nil,
                basis: .judgement("C2"),
                fix: nil,
                cases: [
                    .init(
                        "principal parameter",
                        "a client contract takes no principal, and everything it takes, gives or throws has a coder. "
                            + "`‹contract›.‹name›` takes the principal `‹label›: ‹type›`; the answerer knows who asks, from the session on "
                            + "the server and from the device's owner locally."
                    ),
                    .init(
                        "coderless parameter",
                        "a client contract takes no principal, and everything it takes, gives or throws has a coder. "
                            + "`‹contract›.‹name›` takes ‹reason› (`‹label›`)."
                    ),
                    .init(
                        "coderless result",
                        "a client contract takes no principal, and everything it takes, gives or throws has a coder. "
                            + "`‹contract›.‹name›` gives ‹reason›."
                    ),
                    .init(
                        "untyped throws",
                        "a client contract takes no principal, and everything it takes, gives or throws has a coder. "
                            + "`‹contract›.‹name›` throws `any Error`; throw the contract's own typed failure."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "the requirements of an `@Interface` struct whose name ends in `Client`, for a principal among the "
                        + "parameters, a closure, `any Error` or file address it takes or gives, and untyped throws; other "
                        + "contracts are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "principal parameter",
                        at: "Sources/Census/Census.Survey.Client.swift",
                        "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                            + "        func answers(maker: Maker.ID) async throws(Failure) -> [Answer]\n    }\n}"
                    ),
                    .breach(
                        "closure and untyped throws",
                        at: "Sources/Census/Census.SurveyClient.swift",
                        count: 3,
                        "@Interface\npublic struct SurveyClient: SurveyClient.Interface {\n    public protocol Interface {\n"
                            + "        func export(to file: URL, progress: @Sendable (Double) -> Void) async throws\n    }\n}"
                    ),
                    .passes(
                        "values only",
                        at: "Sources/Census/Census.Survey.Client.swift",
                        "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                            + "        func answers(question: Question.ID) async throws(Failure) -> [Answer]\n    }\n}"
                    ),
                    .passes(
                        "user that is not the asker",
                        at: "Sources/Census/Census.Client.swift",
                        "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                            + "        func repositories(user: GitHub.Login) async throws(Failure) -> [Repository]\n    }\n}"
                    ),
                    .passes(
                        "internal store contract",
                        at: "Sources/Census/Census.Survey.Store.swift",
                        "@Interface\npublic struct Store: Store.Interface {\n    public protocol Interface {\n"
                            + "        func answers(maker: Maker.ID) async throws -> [Answer]\n    }\n}"
                    ),
                ]
            )
        }
    }
#endif
