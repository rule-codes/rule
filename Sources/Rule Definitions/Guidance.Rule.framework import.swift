#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `framework import`: Self {
            Self(
                "framework import",
                statement: "an Apple-only module is imported only in its adapter.",
                reason: nil,
                basis: .judgement("L7"),
                fix: "move the code into that adapter, behind the core interface it implements. This checks the import, not "
                    + "that the adapter implements an interface.",
                cases: [
                    .init(
                        "outside its adapter",
                        "`‹module›` is Apple-only and is imported outside its adapter. Only a target named '… ‹module›' may import it "
                            + "(or its test target). Fix: move the code into that adapter, behind the core interface it implements. This "
                            + "checks the import, not that the adapter implements an interface."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "each import of an Apple framework, against the target its path names; a host, an adapter and its "
                        + "companions are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "in a core target",
                        at: "Sources/Lector/Lector+Extract.swift",
                        "import PDFKit"
                    ),
                    .breach(
                        "re-exported",
                        at: "Sources/Lector Text/exports.swift",
                        "@_exported public import Vision"
                    ),
                    .breach(
                        "of one declaration",
                        at: "Sources/Dossier Shelf/Placement.swift",
                        "import struct PDFKit.PDFDocument"
                    ),
                    .breach(
                        "inside a conditional",
                        at: "Sources/Lector/Lector+Extract.swift",
                        """
                        #if os(macOS)
                        import PDFKit
                        #endif
                        """
                    ),
                    .passes(
                        "in its adapter",
                        at: "Sources/Lector PDFKit/Lector.PDF+PDFKit.swift",
                        "import PDFKit\nimport CoreGraphics"
                    ),
                    .passes(
                        "in its adapter's tests",
                        at: "Tests/Lector PDFKit Tests/Lector.PDF Tests.swift",
                        "import PDFKit"
                    ),
                    .passes(
                        "as a view's companion",
                        at: "Sources/Almanac SwiftUI/Retrieval.View.Preview.swift",
                        "import SwiftUI\nimport PDFKit"
                    ),
                    .passes(
                        "as a drawing's companion",
                        at: "Sources/Acme Books CoreGraphics/Acme_Books.Brand.swift",
                        "import CoreGraphics\nimport CoreText\nimport ImageIO\nimport UniformTypeIdentifiers"
                    ),
                    .passes(
                        "as a movie's companion",
                        at: "Sources/Acme Books Film AVFoundation/Acme_Books_Film.Movie.swift",
                        "import AVFoundation\nimport CoreGraphics"
                    ),
                    .breach(
                        "beyond a drawing's companions",
                        at: "Sources/Acme Books CoreGraphics/Acme_Books.Brand.swift",
                        "import AVFoundation"
                    ),
                    .breach(
                        "near miss",
                        at: "Sources/Lector PDFKitty/Lector.swift",
                        "import PDFKit"
                    ),
                    .breach(
                        "bare filename",
                        at: "main.swift",
                        "import PDFKit"
                    ),
                    .passes(
                        "of swift-feature modules",
                        at: "Sources/Lookout Feature/Settings.swift",
                        "import Feature\nimport Feature_Interface\nimport Dependencies"
                    ),
                    .passes(
                        "portable module",
                        at: "Sources/Lector/Lector.swift",
                        "import Foundation\nimport Dispatch\nimport Observation"
                    ),
                ]
            )
        }
    }
#endif
