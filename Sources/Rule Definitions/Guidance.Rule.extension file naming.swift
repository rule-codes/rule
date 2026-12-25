#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `extension file naming`: Self {
            Self(
                "extension file naming",
                statement: "a file of extensions is named for the type it holds.",
                reason: nil,
                basis: .judgement("API-IMPL-007"),
                fix: nil,
                cases: [
                    .init(
                        "mixed",
                        "file '‹file›.swift' mixes extensions on different base types ('‹bases›'); a mixed-base extension file has no "
                            + "lawful name — split into one file per base type."
                    ),
                    .init("discriminator", "file '‹file›.swift' must use the '‹base› where <discriminator>.swift' shape"),
                    .init(
                        "conformance",
                        "file '‹file›.swift' must be named '‹base›+‹conformance›.swift' for the protocol it adopts, or '‹base›.swift' "
                            + "for the type it holds; a '+' names only a protocol that the file makes the type adopt"
                    ),
                    .init(
                        "no conformance",
                        "file '‹file›.swift' must be named '‹base›.swift' for the type it holds; a '+' names only a protocol that the "
                            + "file makes the type adopt"
                    ),
                    .init(
                        "member",
                        "file '‹file›.swift' must be named '‹base›.‹member›.swift' for the first static member it declares, or "
                            + "'‹base›.swift' for the type it holds"
                    ),
                    .init(
                        "own file",
                        "file '‹file›.swift' names no type that it declares or extends; name it '‹base›.swift' for the type it holds, "
                            + "or, to split it further, for the first static member it declares"
                    ),
                ],
                applies: .not(.path(containing: "/Generated/")),
                check: .detector(
                    sees: "the name of a file under `Sources/` against the types it extends and declares; an upstream package, entry points "
                        + "and names that the nested-path rule reports are passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "upstream licensed package",
                        at: Lint.Place(
                            "Sources/Structure Core/Array.Dynamic+Iteration.swift",
                            beside: Lint.Place.Surroundings(
                                license: .text("MIT License\n\nCopyright (c) 2025 Point-Free, Inc.\n\nPermission is hereby granted")
                            )
                        ),
                        "extension Array.Dynamic { func iterate() {} }"
                    ),
                    .breach(
                        "agpl with upstream notice",
                        at: Lint.Place(
                            "Sources/Structure Core/Array.Dynamic+Iteration.swift",
                            beside: Lint.Place.Surroundings(
                                license: .text(agpl + "\n\nCopyright (c) 2019 Point-Free, Inc.\n\nPermission is hereby granted")
                            )
                        ),
                        "extension Array.Dynamic { func iterate() {} }"
                    ),
                    .breach(
                        "own licensed package",
                        at: Lint.Place(
                            "Sources/Structure Core/Array.Dynamic+Iteration.swift",
                            beside: Lint.Place.Surroundings(
                                license: .text("MIT License\n\nCopyright (c) 2026 Swift Institute\n\nPermission is hereby granted")
                            )
                        ),
                        "extension Array.Dynamic { func iterate() {} }"
                    ),
                    .passes(
                        "own module selector",
                        at: "Sources/Structure Core/Cyclic.Group.swift",
                        "extension Cyclic::Cyclic.Group { func iterate() {} }"
                    ),
                    .passes(
                        "module selector own file",
                        at: "Sources/Structure Core/Swift.Array.swift",
                        "extension Swift::Array { func iterate() {} }"
                    ),
                    .passes(
                        "member own file",
                        at: "Sources/Structure Core/Array.Dynamic.swift",
                        "extension Array.Dynamic { func iterate() {} }"
                    ),
                    .passes(
                        "generic specialisation own file",
                        at: "Sources/Structure Core/Binding<Reminder>.swift",
                        "extension Binding<Reminder> { func dueOn() {} }"
                    ),
                    .breach(
                        "member topic",
                        at: "Sources/Structure Core/Array.Dynamic+Iteration.swift",
                        "extension Array.Dynamic { func iterate() {} }"
                    ),
                    .breach(
                        "conversion after plus",
                        at: "Sources/Algebra Group/Algebra.Group+Algebra.Magma.swift",
                        "extension Algebra.Magma { init(_ group: Algebra.Group<Element>) {} }"
                    ),
                    .passes(
                        "standard-library protocol after plus",
                        at: "Sources/Structure Core/Array.Dynamic+Sendable.swift",
                        "extension Array.Dynamic: Sendable {}"
                    ),
                    .passes(
                        "static member",
                        at: "Sources/Structure Core/Lint.Rule.concurrency example.swift",
                        "extension Lint.Rule { static let `concurrency example` = 1 }"
                    ),
                    .breach(
                        "dotted name of no type",
                        at: "Sources/Structure Core/Lint.Rule.Concurrency.Example.swift",
                        "extension Lint.Rule { static let `concurrency example` = 1 }"
                    ),
                    .passes(
                        "suppression-only where clause",
                        at: "Sources/Structure Core/Array.Dynamic.swift",
                        "extension Array.Dynamic where Element: ~Copyable & ~Escapable { func iterate() {} }"
                    ),
                    .passes(
                        "hoisted base under its public path",
                        at: "Sources/Structure Core/Hash.Indexed+Buffer.Protocol.swift",
                        "extension __HashIndexed: Buffer.`Protocol` where Dense: ~Copyable {}"
                    ),
                    .passes(
                        "test scope",
                        at: "Tests/Structure Tests/Array.Dynamic.swift",
                        "extension Array.Dynamic { func iterate() {} }"
                    ),
                    .outside(
                        "in a generated file",
                        at: "Sources/Vendor/Generated/Vendor.Types.1.swift",
                        "extension Vendor.Order { func iterate() {} }"
                    ),
                ]
            )
        }
    }
#endif
