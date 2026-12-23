#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `architecture foundation type`: Self {
            .`architecture foundation type`(interfaces: [], delegates: false)
        }

        public static func `architecture foundation type`(interfaces: Set<String>, delegates: Bool) -> Self {
            var examples: [Example] = [
                .breach(
                    "qualified use",
                    at: "Sources/Architecture Core/QualifiedUse.swift",
                    "public var payload: Foundation.Data"
                ),
                .passes(
                    "unqualified short name",
                    at: "Sources/Architecture Core/UnqualifiedShortName.swift",
                    "public var payload: Data"
                ),
                .breach(
                    "foundation class",
                    at: "Sources/Architecture Core/Count.swift",
                    "import Foundation\n\npublic var count: NSNumber"
                ),
                .breach(
                    "NSObject subclass conforming to nothing",
                    at: "Sources/Architecture Platform/Bridge.swift",
                    "fileprivate final class Bridge: NSObject {}"
                ),
                .breach(
                    "public NSObject subclass",
                    at: "Sources/Architecture Platform/Bridge.swift",
                    "public final class Bridge: NSObject, Delegate {}"
                ),
                .passes(
                    "integration exemption",
                    at: "Sources/Architecture Foundation Integration/QualifiedUse.swift",
                    "public var payload: Foundation.Data"
                ),
                .passes(
                    "extensions exemption",
                    at: "Sources/Foundation Extensions/QualifiedUse.swift",
                    "public var payload: Foundation.Data"
                ),
                .passes(
                    "platform glue target",
                    at: "Sources/SQLite CloudKit/QualifiedUse.swift",
                    "public var payload: Foundation.Data"
                ),
                .breach(
                    "non glue target",
                    at: "Sources/SQLite Cloud/QualifiedUse.swift",
                    "public var payload: Foundation.Data"
                ),
                .breach(
                    "extensions name is exact",
                    at: "Sources/Foundation Extensions Core/QualifiedUse.swift",
                    "public var payload: Foundation.Data"
                ),
            ]
            if let interface = interfaces.sorted().first {
                examples += [
                    .passes(
                        "interface class in an interface file",
                        at: "Sources/Architecture Platform/Bridge.swift",
                        "import \(interface)\n\nfinal class Bridge: NSView {\n    var window: NSWindow?\n}"
                    ),
                    .breach(
                        "qualified use in an interface file",
                        at: "Sources/Architecture Platform/Payload.swift",
                        "import \(interface)\n\npublic var payload: Foundation.Data"
                    ),
                ]
            }
            examples.append(
                delegates
                    ? .passes(
                        "private NSObject delegate",
                        at: "Sources/Architecture Platform/Bridge.swift",
                        "fileprivate final class Bridge: NSObject, Delegate {}"
                    )
                    : .breach(
                        "private NSObject delegate",
                        at: "Sources/Architecture Platform/Bridge.swift",
                        "fileprivate final class Bridge: NSObject, Delegate {}"
                    )
            )
            if delegates {
                examples.append(
                    .breach(
                        "foundation inside a required delegate",
                        at: "Sources/Architecture Platform/Bridge.swift",
                        "fileprivate final class Bridge: NSObject, Delegate {\n    var count: NSNumber?\n}"
                    )
                )
            }
            return Self(
                "architecture foundation type",
                statement: "no package's main target may USE Foundation types — Foundation-freedom governs use, not just the "
                    + "import statement, and a transitively re-exported Foundation module makes its types nameable without "
                    + "any local import for the import rule to see.",
                reason: "Use rule.codes atoms instead; Foundation-adjacent interop belongs in a separately-declared `* "
                    + "Foundation Integration` subtarget, or in foundation-extensions' `Foundation Extensions` target.",
                basis: .judgement("ARCH-LAYER-007"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "type names that are qualified by a Foundation module or are Foundation classes; integration and extension "
                        + "targets, platform glue, tests, experiments, examples and manifests are passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
