#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `target role`: Self {
            Self(
                "target role",
                statement: "A target is the product's name plus its role.",
                reason: nil,
                basis: .judgement("G2"),
                fix: nil,
                cases: [
                    .init(
                        "no product name",
                        "`‹target›` does not open with the product's name, `‹product›`. A target is the product's name plus its role. "
                            + "Fix: rename it, or move a library that is true of no one product to its own repository (R13)."
                    ),
                    .init(
                        "retired role",
                        "`‹target›` carries a retired role, `‹role›`. The core takes the product's name alone, and a composition is "
                            + "`‹product› App` or `‹product› Server` in its leaf. Fix: rename it to its role."
                    ),
                    .init(
                        "product role in a host",
                        citing: ["R6", "L8"],
                        "`‹target›` carries the product role `‹role›` in a host repository. A host repository holds multi-product "
                            + "assembly only, never domain types, SQL, pages or features. Fix: move it into the owning product root."
                    ),
                    .init(
                        "role in an instance",
                        citing: ["R9", "L8"],
                        "`‹target›` carries the role `‹role›` in an instance repository. An instance holds owner- or "
                            + "jurisdiction-specific values and fixtures only. Fix: add a typed configuration knob in the product root and "
                            + "move this target upstream."
                    ),
                    .init(
                        "root role in a leaf",
                        citing: ["R3", "L8"],
                        "`‹target›` is a root role in a leaf. Code that compiles without the leaf's heavy dependency belongs in the "
                            + "product root so every client and server shares it. Fix: move it into the root package."
                    ),
                    .init(
                        "leaf role in the root",
                        citing: ["G2", "R3"],
                        "`‹target›` is a leaf's role in the root. `SwiftUI`, `Intents`, `App`, `Server` and a target named for a "
                            + "driver or a UI framework live in a leaf, `<product>-app` or `<product>-server`. Fix: move it into its leaf."
                    ),
                ],
                applies: .packageFile,
                check: .detector(
                    sees: "the library targets a manifest declares, by the name of the product and the role that follows it, for the "
                        + "kind of repository the manifest shows",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "a leaf's role and a retired seam in a root",
                        at: "Package.swift",
                        count: 4,
                        #"""
                        let package = Package(name: "acme.books", targets: [
                            .target(name: "Acme Books"), .target(name: "Acme Books SwiftUI"), .target(name: "Acme Books Live"),
                            .target(name: "Acme Books SQLite"), .target(name: "Tally"),
                        ])
                        """#
                    ),
                    .passes(
                        "the roles of a root and of a leaf",
                        at: "Package.swift",
                        #"""
                        let package = Package(name: "acme-books-app", dependencies: [.package(name: "acme.books", path: "..")], targets: [
                            .target(name: "Acme Books SwiftUI"), .target(name: "Acme Books App"), .target(name: "Acme Books WebKit"),
                            .executableTarget(name: "acme-books"), .testTarget(name: "Acme Books App Tests"),
                        ])
                        """#
                    ),
                    .breach(
                        "an instance opens with its code and its product's name",
                        at: "Package.swift",
                        #"""
                        let package = Package(name: "nl.acme.books", dependencies: [.package(url: "https://github.com/acme/acme.books.git", \#
                        branch: "main")], targets: [
                            .target(name: "NL Acme Books"), .target(name: "NL Acme Books Fixture"), .target(name: "Nl Acme Books Words"),
                        ])
                        """#
                    ),
                    .breach(
                        "a root role in a leaf",
                        at: "Package.swift",
                        count: 2,
                        #"""
                        let package = Package(name: "acme-books-app", dependencies: [.package(name: "acme.books", path: "..")], targets: [
                            .target(name: "Acme Books Feature"), .target(name: "Acme Books Store"), .target(name: "Acme Books SwiftUI"),
                        ])
                        """#
                    ),
                    .breach(
                        "a product role in a host or instance",
                        at: "Package.swift",
                        count: 2,
                        #"""
                        let package = Package(name: "acme-host", targets: [
                            .target(name: "Acme Host"), .target(name: "Acme Host SQL"), .target(name: "Acme Host HTML"),
                        ])
                        """#
                    ),
                    .passes(
                        "a product name that differs only in case",
                        at: "Package.swift",
                        #"""
                        let package = Package(name: "law-of-the-sea", targets: [
                            .target(name: "Law of the Sea"), .target(name: "Law of the Sea Store"),
                        ])
                        """#
                    ),
                    .outside(
                        "outside the manifest",
                        at: "Sources/Acme Books SwiftUI/View.swift",
                        "import SwiftUI"
                    ),
                ]
            )
        }
    }
#endif
