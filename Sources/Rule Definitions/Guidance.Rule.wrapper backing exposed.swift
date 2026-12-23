#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `wrapper backing exposed`: Self {
            Self(
                "wrapper backing exposed",
                statement: "wrapper backing property (`_backing` / `_wrapped` / `_underlying`) is exposed at non-private "
                    + "visibility — consumers will reach through (`wrapper._backing.run { … }`) for any operation the "
                    + "wrapper itself doesn't surface, and the wrapper looks fake.",
                reason: "Make the property `private` (or `fileprivate`), and own the primary operation on the wrapper "
                    + "directly. `@usableFromInline` is exempt.",
                basis: .judgement("API-IMPL-011"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `_backing`, `_wrapped` or `_underlying` property of a type that is not private; `@usableFromInline` and protocol "
                        + "witnesses are passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "protocol requirement witness",
                        at: "Sources/Structure Core/Optional.swift",
                        "public protocol _OptionalProtocol<Wrapped> { associatedtype Wrapped; var _wrapped: Wrapped? { get } }\n"
                            + "extension Optional: _OptionalProtocol { public var _wrapped: Wrapped? { self } }"
                    ),
                    .breach(
                        "public backing without a requirement",
                        at: "Sources/Structure Core/Box.swift",
                        "public struct Box { public var _backing: Int }"
                    ),
                    .breach(
                        "internal backing",
                        at: "Sources/Structure Core/Wrapper.swift",
                        "struct Wrapper { var _backing: Int }"
                    ),
                    .passes(
                        "private backing",
                        at: "Sources/Structure Core/Wrapper.swift",
                        "struct Wrapper { private var _backing: Int }"
                    ),
                    .passes(
                        "file scope",
                        at: "Sources/Structure Core/Backing.swift",
                        "var _backing: Int = 0"
                    ),
                ]
            )
        }
    }
#endif
