#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `server seam`: Self {
            Self(
                "server seam",
                statement: "`X Server` composes the server: it opens the stores and mounts Site, and has no UI.",
                reason: nil,
                basis: .judgement(nil),
                fix: "move the code that needs the framework into the app leaf, its `X App` composition or an adapter there.",
                applies: .packageFile,
                check: .detector(
                    sees: "the imports of `SwiftUI`, `AppKit` and `UIKit` in the files of each target of a manifest whose name ends in ` "
                        + "Server`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "a UI framework in the server's composition",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: ["Sources/Dossier Server/Composition.swift": "import SwiftUI"])
                        ),
                        #"let package = Package(name: "dossier-server", targets: [.target(name: "Dossier Server")])"#
                    ),
                    .passes(
                        "the database in the server's composition",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Dossier Server/Composition.swift": "import Dossier_Store\nimport PostgreSQL\nimport Dossier_Site"
                            ])
                        ),
                        #"let package = Package(name: "dossier-server", targets: [.target(name: "Dossier Server")])"#
                    ),
                    .passes(
                        "the app's composition has UI",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Dossier App/Composition.swift": "import SwiftUI\nimport Dossier_Store"
                            ])
                        ),
                        #"let package = Package(name: "dossier-app", targets: [.target(name: "Dossier App")])"#
                    ),
                    .outside(
                        "outside the manifest",
                        at: "Sources/Dossier Server/Composition.swift",
                        "import SwiftUI"
                    ),
                ]
            )
        }
    }
#endif
