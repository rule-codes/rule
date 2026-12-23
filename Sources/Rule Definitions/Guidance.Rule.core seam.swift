#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `core seam`: Self {
            Self(
                "core seam",
                statement: "A core target holds values and contracts, with no storage engine, UI framework or platform framework .",
                reason: nil,
                basis: .judgement("R2"),
                fix: nil,
                applies: .packageFile,
                check: .detector(
                    sees: "the imports of the files of each core target that a manifest declares, against the storage engines, UI "
                        + "frameworks and platform frameworks it lists",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "engine in a core beside its SQL target",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Dossier/Access.Error.swift": "public import ISO_9075_Call_Level_Interface"
                            ])
                        ),
                        #"let package = Package(name: "dossier", targets: [.target(name: "Dossier"), .target(name: "Dossier SQL")])"#
                    ),
                    .breach(
                        "framework in the package's own target",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: ["Sources/Spindles/Process.swift": "import SwiftUI\nimport PDFKit"])
                        ),
                        count: 2,
                        #"let package = Package(name: "swift-spindles", targets: [.target(name: "Spindles")])"#
                    ),
                    .passes(
                        "adapter and portable imports",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Dossier/Reading.swift": "import Foundation\nimport Dependencies",
                                "Sources/Dossier Store/Store.swift": "import ISO_9075_Call_Level_Interface\nimport SQL",
                            ])
                        ),
                        #"let package = Package(name: "dossier", targets: [.target(name: "Dossier"), .target(name: "Dossier Store")])"#
                    ),
                    .outside(
                        "outside the manifest",
                        at: "Sources/Dossier/Reading.swift",
                        "import SQLite"
                    ),
                ]
            )
        }
    }
#endif
