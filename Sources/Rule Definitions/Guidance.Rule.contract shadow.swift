#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `contract shadow`: Self {
            Self(
                "contract shadow",
                statement: "an `@Interface` contract gives its calls as data (`Call`) and its client as the struct itself; nothing "
                    + "names its operations again by hand.",
                reason: nil,
                basis: .judgement("C1"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "an enum whose cases, or a struct whose closure properties, include every operation of a contract "
                        + "that has two or more; the contract itself is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "route enum and client struct",
                        at: "Sources/Census/Census.Client.swift",
                        count: 2,
                        "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                            + "        func answers(question: Question.ID) async throws(Failure) -> [Answer]\n"
                            + "        func publish(survey: Survey.ID) async throws(Failure)\n    }\n}\n"
                            + "enum Route { case answers(Question.ID), publish(Survey.ID) }\n"
                            + "struct LiveClient {\n    var answers: (Question.ID) async throws -> [Answer]\n"
                            + "    var publish: (Survey.ID) async throws -> Void\n}"
                    ),
                    .passes(
                        "the contract alone",
                        at: "Sources/Census/Census.Client.swift",
                        "@Interface\npublic struct Client: Client.Interface {\n    public protocol Interface {\n"
                            + "        func answers(question: Question.ID) async throws(Failure) -> [Answer]\n"
                            + "        func publish(survey: Survey.ID) async throws(Failure)\n    }\n}\n"
                            + "enum Tab { case answers, surveys }"
                    ),
                ]
            )
        }
    }
#endif
