#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `exported target`: Self {
            let statement =
                "the root target of a package declares the package's namespace and re-exports none of its other targets; "
                + "the part targets depend on it."
            return Self(
                "exported target",
                statement: statement,
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "re-export",
                        "\(statement) `‹owner›` re-exports `‹target›`. Remove the re-export; a consumer imports the part it uses."
                    )
                ],
                applies: .not(.path(containing: "/Generated/")),
                check: .detector(
                    sees: "the `@_exported` imports in the primary target of a package that name another of its targets; files "
                        + "with no package or in a target that is not regular are passed over; so is a file under a folder named Generated",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "a part of its own package",
                        at: Lint.Place(
                            "Sources/IEC 61966/exports.swift",
                            beside: .init(
                                files: [
                                    "Package.swift": """
                                    let package = Package(
                                        name: "iec-61966",
                                        targets: [
                                            .target(name: "IEC 61966 2-1", dependencies: [.product(name: "IEC", package: "iec-publications")]),
                                            .target(name: "IEC 61966", dependencies: [.target(name: "IEC 61966 2-1")]),
                                        ]
                                    )
                                    """,
                                    "Sources/IEC 61966 2-1/SRGB.swift": "extension IEC.`61966` {\n    public struct SRGB {}\n}",
                                ],
                                onDisk: true
                            )
                        ),
                        "@_exported public import IEC\n@_exported public import IEC_61966_2_1"
                    ),
                    .outside(
                        "without a package",
                        at: "Sources/Owner/exports.swift",
                        "@_exported public import Owner_Part"
                    ),
                    .outside(
                        "in a generated file, whose types stand apart only to build at the same time",
                        at: "Sources/Vendor/Generated/Vendor.Exports.swift",
                        "@_exported public import Vendor_Types"
                    ),
                    .outside(
                        "test",
                        at: "Tests/Owner Tests/exports.swift",
                        "@_exported public import Owner_Part"
                    ),
                ]
            )
        }
    }
#endif
