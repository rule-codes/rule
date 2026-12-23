#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `xcode package reference`: Self {
            Self(
                "xcode package reference",
                statement: "an Xcode project references only the local packages beside it: `.`, its own leaf, and `..`, its root.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                applies: .projectOrRootManifest,
                check: .detector(
                    sees: "the `relativePath` of each local package in an Xcode project, read from the project file or from "
                        + "the root manifest",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "another checkout",
                        at: "census-app/Census.xcodeproj/project.pbxproj",
                        "relativePath = \"../../rule-codes/sqlite\";\nrelativePath = ..;"
                    ),
                    .passes(
                        "the leaf and its root",
                        at: "census-app/Census.xcodeproj/project.pbxproj",
                        "relativePath = .;\nrelativePath = ..;"
                    ),
                ]
            )
        }
    }
#endif
