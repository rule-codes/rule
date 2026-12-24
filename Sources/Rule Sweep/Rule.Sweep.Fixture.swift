#if Command
    package import JSON
    internal import Rule

    extension Rule.Sweep {
        package enum Fixture: Swift.Sendable, Swift.Equatable {
            case tests
            case build
            case allocations

            package init(check: Swift.String) {
                switch check {
                case "allocations": self = .allocations
                case "embedded", "ios", "tvos", "watchos", "visionos": self = .build
                default: self = .tests
                }
            }
        }
    }

    extension Rule.Sweep.Fixture {
        package static let name = "must-fail"

        package static let reason = "the package that must fail"

        package func files(broken: Swift.Bool) -> [(path: Swift.String, text: Swift.String)] {
            var targets = #"        .target(name: "Must Fail"),"#
            if self == .tests {
                targets += "\n" + #"        .testTarget(name: "Must Fail Tests", dependencies: ["Must Fail"]),"#
            }
            let manifest = """
                // swift-tools-version: 6.4

                import PackageDescription

                let package = Package(
                    name: "\(Self.name)",
                    platforms: [.macOS(.v27)],
                    products: [.library(name: "Must Fail", targets: ["Must Fail"])],
                    targets: [
                \(targets)
                    ],
                    swiftLanguageModes: [.v6]
                )

                """
            var files = [(path: "Package.swift", text: manifest)]
            let source: Swift.String =
                switch self {
                case .tests:
                    """
                    public enum MustFail {
                        public static let broken = \(broken)
                    }

                    """

                case .build:
                    broken ? "#error(\"\(Self.reason)\")\n" : "public enum MustFail {}\n"

                case .allocations:
                    broken
                        ? """
                        public enum MustFail {
                            public static func over() -> Swift.Int {
                                var values: [Swift.Int] = []
                                for index in 0..<1_000 { values.append(index) }
                                return values.count
                            }
                        }

                        """
                        : """
                        public enum MustFail {
                            public static func over() -> Swift.Int { 1_000 }
                        }

                        """
                }
            files.append((path: "Sources/Must Fail/Must Fail.swift", text: source))
            if self == .tests {
                let test = """
                    import Must_Fail
                    import Testing

                    @Test
                    func `the package that must fail`() {
                        #expect(!MustFail.broken, "\(Self.reason)")
                    }

                    """
                files.append((path: "Tests/Must Fail Tests/Must Fail Tests.swift", text: test))
            }
            return files
        }

        package func judge(results: [JSON], logs: Swift.String) -> (failed: Swift.Bool, detail: Swift.String) {
            guard let result = results.first(where: { Swift.String($0["name"]) == Self.name }) else {
                return (false, "it has no result")
            }
            let state = Swift.String(result["state"])
            let detail = Swift.String(result["detail"])
            guard state == "red" else { return (false, "it is \(state), not red: \(detail)") }
            switch self {
            case .allocations:
                guard (Swift.Int(result["over"]) ?? 0) > 0 else { return (false, "it is red with no call over its limit: \(detail)") }

            case .tests, .build:
                guard detail.contains(Self.reason) || logs.contains(Self.reason) else {
                    return (false, "it is red for another reason: \(detail)")
                }
            }
            return (true, "it fails for its stated reason: \(detail)")
        }

        package static func measured(results: [JSON], planned: Swift.Bool) -> Swift.Bool {
            let states = results.map { Swift.String($0["state"]) }
            if states.contains("green") || states.contains("red") { return true }
            return !planned || !(states.isEmpty || states.contains("notrun"))
        }
    }
#endif
