#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `platform framework import`: Self {
            Self(
                "platform framework import",
                statement: "a platform framework is imported only in the adapter target named for it.",
                reason: nil,
                basis: .judgement("I2"),
                fix: nil,
                applies: .all([.inTarget, .not(.tests)]),
                check: .detector(
                    sees: "the imports at the top level of a file, those inside `#if` included, against the words of its "
                        + "target's name; tests, files outside a target and, in a fork, an import the upstream's target has are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "in the primary target",
                        at: "Sources/Picture/Picture.swift",
                        "import AppKit\npublic struct Picture {}"
                    ),
                    .breach(
                        "in a target named for another role",
                        at: "Sources/Sound File/Decoder.swift",
                        "import AVFoundation\npublic struct Decoder {}"
                    ),
                    .passes(
                        "in its adapter target",
                        at: "Sources/Picture AppKit/NSImage+Picture.swift",
                        "public import AppKit\nextension NSImage {}"
                    ),
                    .passes(
                        "in an adapter named without kit",
                        at: "Sources/Capture Screen Capture/Stream.swift",
                        "import ScreenCaptureKit\npublic struct Stream {}"
                    ),
                    .outside(
                        "in a test target",
                        at: "Tests/Picture Tests/Picture Tests.swift",
                        "import AppKit"
                    ),
                    .outside(
                        "outside a target",
                        at: "Hosts/App.swift",
                        "import SwiftUI"
                    ),
                ]
            )
        }
    }
#endif
