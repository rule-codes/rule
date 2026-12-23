#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Package
    import Rule
    import Testing

    @testable import Rule_Linter_Rule_Architecture

    extension Lint.Rule {
        @Suite struct Phrasing {
            @Test func `capability before noun controls hold`() {
                for outcome in Lint.Rule.`capability before noun`.outcomes() {
                    #expect(outcome.holds, "\(outcome)")
                }
                let formatterRepo = Rule::Rule.Repository.Coordinate(name: "formatter", kind: .atom)
                for outcome in Lint.Rule.`capability before noun`(in: formatterRepo).outcomes() {
                    #expect(outcome.holds, "\(outcome)")
                }
            }

            @Test func `top level type owner controls hold`() {
                for outcome in Lint.Rule.`top level type owner`.outcomes() {
                    #expect(outcome.holds, "\(outcome)")
                }
                let repos: [Rule::Rule.Repository.Coordinate] = [
                    .init(name: "package", kind: .atom),
                    .init(name: "file-system", kind: .atom),
                    .init(name: "buffer-linear", kind: .atom),
                    .init(name: "json", kind: .composition),
                ]
                for repo in repos {
                    for outcome in Lint.Rule.`top level type owner`(in: repo).outcomes() {
                        #expect(outcome.holds, "\(repo.name): \(outcome)")
                    }
                }
            }

            @Test func `a package's words are its name's without the prefix its concept loses`() {
                #expect(architecturePackageWords(of: "swift-file-system") == ["file", "system"])
                #expect(architecturePackageWords(of: "File-System") == ["file", "system"])
                #expect(architecturePackageWords(of: "swift-swift-syntax") == ["swift", "syntax"])
                #expect(architecturePackageWords(of: "swift") == ["swift"])
                #expect(architecturePackageWords(of: "swift-").isEmpty)
            }

            @Test func `how a name separates its words never decides whose type it is`() {
                let spaced = Lint.Source.parsed(
                    from: "public enum `File System` {}",
                    file: "/workspace/swift-file-system/Sources/File System/File System.swift"
                )
                let owner = Rule::Rule.Repository.Coordinate(name: "file-system", kind: .atom)
                #expect(Lint.Rule.`top level type owner`(in: owner).observe(spaced, .warning).findings.isEmpty)
            }
        }
    }
#endif
