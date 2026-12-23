#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var forwarder: Self {
            Self(
                "forwarder",
                statement: "this declaration keeps an old name for one landing.",
                reason: "Build the packages that use this one, apply the compiler's warnings to them with `rule codes rename --log <build "
                    + "output> <checkouts>`, and delete the forwarder when a build of them warns nowhere.",
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "an `@available` attribute that is `deprecated` and has `renamed:` or a message that starts with `rewrite: `",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "renamed",
                        at: "Sources/Forwarder Core/Renamed.swift",
                        "@available(*, deprecated, renamed: \"modify(_:)\") public func withUnique() {}"
                    ),
                    .breach(
                        "rewrite",
                        at: "Sources/Forwarder Core/Rewrite.swift",
                        "@available(*, deprecated, message: \"rewrite: remove(from: .front)\") public func removeFront() {}"
                    ),
                    .passes(
                        "deprecated with another message",
                        at: "Sources/Forwarder Core/Deprecated.swift",
                        "@available(*, deprecated, message: \"use the typed form\") public func old() {}"
                    ),
                ]
            )
        }
    }
#endif
