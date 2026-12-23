#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `default isolation`: Self {
            Self(
                "default isolation",
                statement: "`.defaultIsolation(MainActor.self)` makes every declaration of a library `@MainActor` and pins every consumer "
                    + "to the main actor.",
                reason: "Keep the library nonisolated and let the caller's isolation flow through `nonisolated(nonsending)`; set it "
                    + "only on a test target.",
                basis: .judgement(nil),
                fix: nil,
                applies: .manifest,
                check: .detector(
                    sees: "each `.defaultIsolation(MainActor.self)` of a manifest; one that only test, executable or plugin targets can "
                        + "take is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "library target",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", targets: ["
                            + ".target(name: \"X\", swiftSettings: [.defaultIsolation(MainActor.self)])])"
                    ),
                    .passes(
                        "test target",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", targets: ["
                            + ".testTarget(name: \"X Tests\", swiftSettings: [.defaultIsolation(MainActor.self)])])"
                    ),
                    .outside(
                        "outside manifest",
                        at: "Sources/Fixture/Fixture.swift",
                        "let settings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]"
                    ),
                ]
            )
        }
    }
#endif
