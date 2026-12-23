#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `foundation import`: Self {
            Self(
                "foundation import",
                statement: "no package's main target may import the Foundation module family (`Foundation`, "
                    + "`FoundationEssentials`, `FoundationNetworking`, `FoundationXML`), whatever the package's class.",
                reason: "Use rule.codes atoms (`Time`, `Binary`, etc.) instead. Foundation-adjacent interop belongs in a "
                    + "separately-declared `* Foundation Integration` subtarget that consumers opt into, never the main "
                    + "target; foundation-extensions' `Foundation Extensions` target is the one exception. A file of a "
                    + "package plugin (it imports `PackagePlugin`) is not reported: a plugin can take no package's "
                    + "library, and `PluginContext` hands it Foundation's `URL`. In a fork, an import that the "
                    + "same target of its upstream has at the stated baseline is not reported; one the fork added is.",
                basis: .judgement("ARCH-LAYER-007"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "every import of a Foundation module; tests, experiments, examples, manifests, package plugins, "
                        + "platform glue, and `* Foundation Integration` and `Foundation Extensions` targets are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "main target",
                        at: "Sources/Foundation Core/FoundationImport.swift",
                        "import Foundation"
                    ),
                    .breach(
                        "public import",
                        at: "Sources/Foundation Core/PublicImport.swift",
                        "public import Foundation"
                    ),
                    .breach(
                        "exported import",
                        at: "Sources/Foundation Core/ExportedImport.swift",
                        "@_exported import Foundation"
                    ),
                    .breach(
                        "networking module",
                        at: "Sources/Foundation Core/NetworkingImport.swift",
                        "import FoundationNetworking"
                    ),
                    .breach(
                        "xml module",
                        at: "Sources/Foundation Core/XMLImport.swift",
                        "import FoundationXML"
                    ),
                    .breach(
                        "essentials module",
                        at: "Sources/Foundation Core/EssentialsImport.swift",
                        "import FoundationEssentials"
                    ),
                    .breach(
                        "scoped declaration import",
                        at: "Sources/Foundation Core/ScopedImport.swift",
                        "import struct Foundation.Date"
                    ),
                    .passes(
                        "test target",
                        at: "Tests/Foundation Core Tests/FoundationImport.swift",
                        "import Foundation"
                    ),
                    .passes(
                        "nested package test target",
                        at: "Nested/Tests/Foundation Core Tests/FoundationImport.swift",
                        "import Foundation"
                    ),
                    .passes(
                        "package manifest",
                        at: "Package.swift",
                        "import Foundation"
                    ),
                    .passes(
                        "unrelated module",
                        at: "Sources/Foundation Core/BinaryPrimitivesImport.swift",
                        "import Binary"
                    ),
                    .passes(
                        "integration target",
                        at: "Sources/Foundation Foundation Integration/FoundationImport.swift",
                        "import Foundation"
                    ),
                    .passes(
                        "extensions target",
                        at: "Sources/Foundation Extensions/FoundationImport.swift",
                        "public import Foundation"
                    ),
                    .breach(
                        "extensions name is exact",
                        at: "Sources/Foundation Extensions Core/FoundationImport.swift",
                        "import Foundation"
                    ),
                    .passes(
                        "platform glue target",
                        at: "Sources/SQLite CloudKit/FoundationImport.swift",
                        "import Foundation"
                    ),
                    .passes(
                        "framework named target",
                        at: "Sources/CloudKit/FoundationImport.swift",
                        "import Foundation"
                    ),
                    .breach(
                        "non glue target",
                        at: "Sources/SQLite Cloud/FoundationImport.swift",
                        "import Foundation"
                    ),
                    .passes(
                        "package plugin",
                        at: "Sources/Foundation Stamp/Stamp.swift",
                        "import Foundation\nimport PackagePlugin"
                    ),
                ]
            )
        }
    }
#endif
