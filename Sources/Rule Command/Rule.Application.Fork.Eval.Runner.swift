#if Command
    import Rule
    import Rule_Composition
    import Rule_Fork
    internal import Package

    extension Rule.Application.Fork.Eval {
        struct Runner: Sendable {
            let side: Swift.String
            let suites: [Rule::Rule.Fork.Eval.Suite]
            let programs: [Swift.String: Swift.String]
            let xctest: Swift.String
            let testing: Swift.String
            let frameworks: [Swift.String]

            init(package: Swift.String, side: Swift.String, _ counter: Counter) async throws(Rule::Rule.Error) {
                self.side = side
                let listed = try await counter.run(["swift", "test", "list", "--skip-build", "-c", "release"], in: package)
                suites = Rule::Rule.Fork.Eval.Suite.all(listed: listed)
                let folder = try await Sides.products(of: package, counter)
                var programs: [Swift.String: Swift.String] = [:]
                #if os(macOS)
                    let suffix = ".xctest"
                    func found(_ name: Swift.String) async throws(Rule::Rule.Error) -> Swift.String {
                        Swift.String(try await counter.run(["xcrun"] + name.split(separator: " ").map(Swift.String.init)).prefix { !$0.isNewline })
                    }
                    let swift = try await found("-f swift")
                    let platform = try await found("--sdk macosx --show-sdk-platform-path")
                    xctest = try await found("-f xctest")
                    testing = "\(swift.dropLast("/bin/swift".count))/libexec/swift/pm/swiftpm-testing-helper"
                    frameworks = [
                        "DYLD_FRAMEWORK_PATH=\(platform)/Developer/Library/Frameworks",
                        "DYLD_LIBRARY_PATH=\(platform)/Developer/usr/lib",
                    ]
                #else
                    let suffix = "-test-runner"
                    (xctest, testing, frameworks) = ("", "", [])
                #endif
                for entry in Rule.Application.Fork.Surface.entries(of: folder) where entry.hasSuffix(suffix) {
                    programs[Package::Package.Module(of: Swift.String(entry.dropLast(suffix.count))).name] = "\(folder)/\(entry)"
                }
                self.programs = programs
            }
        }
    }

    extension Rule.Application.Fork.Eval.Runner {
        typealias Suite = Rule::Rule.Fork.Eval.Suite
        typealias Counter = Rule.Application.Fork.Eval.Counter
        typealias Outcome = Rule.Application.Fork.Eval.Found.Outcome

        static let nothing = "RuleForkEvalNothing"

        func count(_ suite: Suite, less floor: Rule::Rule.Fork.Eval.Amounts?, _ counter: Counter) async -> Outcome {
            guard let floor else { return .failure(.process("a run of no test left no counts")) }
            do throws(Rule::Rule.Error) {
                let counted = try await counter.count(try program(suite), as: "\(side) \(suite.name)", variables: frameworks)
                return .success(counted.less(floor))
            } catch {
                return .failure(error)
            }
        }

        func floor(of suite: Suite, _ counter: Counter) async -> Rule::Rule.Fork.Eval.Amounts? {
            let none = Suite(name: "\(suite.module).\(Self.nothing)", library: suite.library)
            do throws(Rule::Rule.Error) {
                return try await counter.count(try program(none), as: "\(side) nothing \(suite.module) \(suite.library.rawValue)", ending: false, variables: frameworks)
            } catch {
                return nil
            }
        }

        private func program(_ suite: Suite) throws(Rule::Rule.Error) -> [Swift.String] {
            guard let built = programs[suite.module] else { throw .process("no built tests of \(suite.module)") }
            #if os(macOS)
                let name = Swift.String((built.split(separator: "/").last ?? "").dropLast(".xctest".count))
                switch suite.library {
                case .xctest: return [xctest, "-XCTest", suite.name, built]

                case .testing:
                    let binary = "\(built)/Contents/MacOS/\(name)"
                    return [testing, "--test-bundle-path", binary, "--filter", suite.pattern, binary, "--testing-library", suite.library.rawValue]
                }
            #else
                switch suite.library {
                case .xctest: return [built, suite.name]
                case .testing: return [built, "--testing-library", suite.library.rawValue, "--filter", suite.pattern]
                }
            #endif
        }
    }
#endif
