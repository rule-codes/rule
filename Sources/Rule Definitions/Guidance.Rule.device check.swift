#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `device check`: Self {
            Self(
                "device check",
                statement: "An app reads no device: no `UIDevice`, `userInterfaceIdiom` or `UIScreen.main`.",
                reason: nil,
                basis: .judgement("T6"),
                fix: "let the system adapt (size classes, `NavigationSplitView`); a platform branch only for an API that differs, with "
                    + "a comment saying which.",
                cases: [
                    .init(
                        "read",
                        "An app reads no device: no `UIDevice`, `userInterfaceIdiom` or `UIScreen.main`. Here: ‹detail›. This rule "
                            + "checks for device checks, `UIDevice`, `userInterfaceIdiom` and `UIScreen.main`, in every source file of the "
                            + "app, adapters included (tests are exempt). iOS and macOS stay at parity from one declaration. Fix: let the "
                            + "system adapt (size classes, `NavigationSplitView`); a platform branch only for an API that differs, with a "
                            + "comment saying which."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "`UIDevice`, `userInterfaceIdiom` and `UIScreen.main` in every source file but tests",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "checks",
                        at: "Sources/Almanac SwiftUI/Layout.swift",
                        count: 3,
                        """
                        struct Layout {
                          var compact: Bool { UIDevice.current.userInterfaceIdiom == .phone || UIScreen.main.bounds.width < 400 }
                        }
                        """
                    ),
                    .passes(
                        "size classes",
                        at: "Sources/Almanac SwiftUI/Layout.swift",
                        """
                        struct Layout: View {
                          @Environment(\\.horizontalSizeClass) var size
                          var body: some View { Text("A") }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
