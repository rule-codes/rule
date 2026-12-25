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
            case interface
            case readme
            case coverage
            case conformances
            case laws
        }
    }

    extension Rule.Sweep.Method {
        package var prefixes: [Swift.String] {
            guard self != .tests, self != .package else { return [] }
            let command = "Sources/Rule Command/Rule.Application."
            let keying = [
                "Rule Sweep/Rule.Sweep.Method", "Rule Sweep/Rule.Sweep.Subject", "Rule Sweep/Rule.Sweep.Lint.Identity", "Rule Command/Rule.Application.Sweep.Measuring",
                "Rule Command/Rule.Application.Sweep.Form", "Rule Command/Rule.Application.Sweep.Pinned", "Rule Command/Rule.Application.Tag.Release",
            ].map {
                "Sources/\($0).swift"
            }
            let counting = ["Sources/Rule Sweep/Rule.Sweep.Checks", command + "Sweep.Checks", command + "Sweep.step", command + "Sweep.swift"]
            let reporting = ["Sources/Rule Sweep/Rule.Sweep.Reports", command + "Sweep.Reports", command + "Sweep.swift"]
            let deciding: [Swift.String] =
                switch self {
                case .tests, .package:
                    []

                case .allocations:
                    counting + [command + "Allocations", command + "Rename", command + "Sweep.Lint.swift", "Sources/Rule Counted/"]

                case .validate:
                    counting + ["Sources/Rule Command/Rule.CI.Command", "Sources/Rule CI Validation/", "Sources/Rule CI Workflow/", "Sources/Rule Repository Policy/"]

                case .hops:
                    counting + [command + "Hops", command + "Allocations"]

                case .hidden:
                    counting + [command + "Hidden", command + "Secrets", command + "Allocations", command + "Coverage"]

                case .interface:
                    reporting

                case .readme:
                    reporting + [command + "Readme", command + "Laws", "Sources/Rule Readme/", "Sources/Rule Laws/", "Sources/Rule/Rule.Inventory", "Sources/Rule Sweep/Rule.Sweep.Checks"]

                case .coverage:
                    reporting + [
                        command + "Coverage", command + "Allocations", command + "Break.Timed", command + "Sweep.Lint.swift",
                        "Sources/Rule Coverage/", "Sources/Rule Counted/", "Sources/Rule Sweep/Rule.Sweep.Reason",
                    ]

                case .conformances:
                    reporting + [
                        command + "Conformances", command + "Allocations", command + "Sweep.Lint.swift", "Sources/Rule Conformance/",
                        "Sources/Rule Counted/",
                    ]

                case .laws:
                    reporting + [
                        command + "Laws", command + "Coverage", command + "Allocations", command + "Break.Timed", command + "Sweep.Lint.swift",
                        "Sources/Rule Laws/", "Sources/Rule Readme/Rule.Readme.Manifest", "Sources/Rule Coverage/", "Sources/Rule Counted/",
                    ]
                }
            return keying + deciding
        }

        package func version(listing: Swift.String) -> Swift.String {
            let prefixes = prefixes
            let digest = Rule.Sweep.Lint.Identity.digest(listing: listing, title: "rule \(rawValue) \(revision)") { path in
                prefixes.contains { path.hasPrefix($0) }
            }
            return "\(rawValue):\(digest)"
        }
    }
#endif
