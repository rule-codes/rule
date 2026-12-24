#if Command
    internal import Rule

    extension Rule.Sweep {
        package enum Method: Swift.String, Swift.CaseIterable, Swift.Sendable {
            case tests
            case package
            case allocations
            case validate
            case hops
            case hidden
        }
    }

    extension Rule.Sweep.Method {
        package var prefixes: [Swift.String] {
            let command = "Sources/Rule Command/Rule.Application."
            let running = ["Sweep.swift", "Sweep.Checkout", "Sweep.Container", "Sweep.step", "Compose", "Rename"].map { command + $0 }
            let keying = [
                "Rule Sweep/Rule.Sweep.Method", "Rule Sweep/Rule.Sweep.Subject", "Rule Sweep/Rule.Sweep.Lint.Identity", "Rule Command/Rule.Application.Sweep.Measuring",
                "Rule Command/Rule.Application.Sweep.Form", "Rule Command/Rule.Application.Sweep.Pinned", "Rule Command/Rule.Application.Tag.Release",
            ].map {
                "Sources/\($0).swift"
            }
            let judging = ["Outage", "Proof", "Reason"].map { "Sources/Rule Sweep/Rule.Sweep.\($0)" }
            let counting = ["Sources/Rule Sweep/Rule.Sweep.Checks", command + "Sweep.Checks", command + "Sweep.step", command + "Sweep.swift"]
            let deciding: [Swift.String] =
                switch self {
                case .tests:
                    running + judging + [command + "Sweep.Part", command + "Sweep.Graph", "Sources/Rule Composition/", "Sources/Rule Sweep/Rule.Sweep.XUnit"]

                case .package:
                    running + judging
                        + [
                            command + "Sweep.Package", command + "Sweep.Part", command + "Sweep.Graph", "Sources/Rule Composition/",
                            "Sources/Rule Sweep/Rule.Sweep.Device", "Sources/Rule Sweep/Rule.Sweep.Embedded",
                        ]

                case .allocations:
                    counting + [command + "Allocations", command + "Rename", command + "Sweep.Lint.swift", "Sources/Rule Counted/"]

                case .validate:
                    counting + ["Sources/Rule Command/Rule.CI.Command", "Sources/Rule CI Validation/", "Sources/Rule CI Workflow/", "Sources/Rule Repository Policy/"]

                case .hops:
                    counting + [command + "Hops", command + "Allocations"]

                case .hidden:
                    counting + [command + "Hidden", command + "Secrets", command + "Allocations", command + "Coverage"]
                }
            return keying + deciding
        }

        package func version(listing: Swift.String) -> Swift.String {
            let prefixes = prefixes
            let digest = Rule.Sweep.Lint.Identity.digest(listing: listing, title: "rule \(rawValue) 1") { path in
                !path.hasPrefix("Sources/Rule Composition/Rule.Composition.Workspace") && prefixes.contains { path.hasPrefix($0) }
            }
            return "\(rawValue):\(digest)"
        }
    }
#endif
