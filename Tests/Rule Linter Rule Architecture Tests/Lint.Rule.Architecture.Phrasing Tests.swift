import Lint
import Linter_Rule_Test_Support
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

        @Test func `cross package type splice controls hold`() {
            for outcome in Lint.Rule.`cross package type splice`.outcomes() {
                #expect(outcome.holds, "\(outcome)")
            }
            let repos: [Rule::Rule.Repository.Coordinate] = [
                .init(name: "time", kind: .atom),
                .init(name: "buffer-linear", kind: .atom),
                .init(name: "picture-watercolor", kind: .composition),
                .init(name: "picture", kind: .composition),
                .init(name: "linux-standard", kind: .standard),
                .init(name: "motion-reel", kind: .composition),
                .init(name: "transcript-heard", kind: .composition),
            ]
            for repo in repos {
                for outcome in Lint.Rule.`cross package type splice`(in: repo).outcomes() {
                    #expect(outcome.holds, "\(repo.name): \(outcome)")
                }
            }
        }

        @Test func `cross package type splice allows the path its package name owns`() {
            let source = """
                extension Transcript {
                    public enum Dictation {}
                }
                extension Transcript.Dictation {
                    public struct Segment {
                        public struct Word {}
                    }
                }
                """
            let named = Rule::Rule.Repository.Coordinate(
                name: "transcript-dictation",
                kind: .composition
            )
            let other = Rule::Rule.Repository.Coordinate(name: "picture", kind: .composition)
            let file = "/workspace/repo/Sources/Transcript Dictation/Transcript.Dictation.swift"
            let namedSource = Lint.Source.parsed(from: source, file: file)
            let otherSource = Lint.Source.parsed(from: source, file: file)
            #expect(Lint.Rule.`cross package type splice`(in: named).observe(namedSource, .warning).findings.isEmpty)
            #expect(Lint.Rule.`cross package type splice`(in: other).observe(otherSource, .warning).findings.count == 2)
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

            let splice = "extension Picture {\n    public enum Watercolor {}\n}"
            let file = "/workspace/repo/Sources/Picture Watercolor/Picture.Watercolor.swift"
            let dotted = Rule::Rule.Repository.Coordinate(name: "picture.watercolor", kind: .composition)
            let other = Rule::Rule.Repository.Coordinate(name: "picture.gouache", kind: .composition)
            #expect(
                Lint.Rule.`cross package type splice`(in: dotted)
                    .observe(Lint.Source.parsed(from: splice, file: file), .warning).findings.isEmpty
            )
            #expect(
                Lint.Rule.`cross package type splice`(in: other)
                    .observe(Lint.Source.parsed(from: splice, file: file), .warning).findings.count == 1
            )
        }
    }
}

extension Lint.Rule {
    @Suite struct `Phrasing in rule-codes` {
        static let splice = "extension RFC {\n    public enum Zebra {}\n}"
        static let file = "/workspace/repo/Sources/Owner/Owner.swift"

        static func findings(_ source: Swift::String, in repository: Rule::Rule.Repository.Coordinate) -> Swift::Int {
            Lint.Rule.`cross package type splice`(in: repository)
                .observe(Lint.Source.parsed(from: source, file: file), .warning).findings.count
        }

        @Test func `a standards package's authority is the first word of its name`() {
            let rfc = Rule::Rule.Repository.Coordinate(name: "ietf-rfc-3986", kind: .standard)
            let github = Rule::Rule.Repository.Coordinate(name: "github-standard", kind: .standard)
            #expect(Self.findings(Self.splice, in: rfc) == 0)
            #expect(Self.findings(Self.splice, in: github) == 1)
            let windows = Rule::Rule.Repository.Coordinate(
                name: "microsoft-windows-32",
                kind: .standard
            )
            #expect(Self.findings("extension Windows {\n    public enum Zebra {}\n}", in: windows) == 0)
            let units = Rule::Rule.Repository.Coordinate(
                name: "bipm-international-system-of-units",
                kind: .standard
            )
            #expect(Self.findings("extension SI {\n    public enum Zebra {}\n}", in: units) == 0)
            let fips = Rule::Rule.Repository.Coordinate(name: "fips-186-5", kind: .standard)
            #expect(Self.findings("extension NIST {\n    public enum Zebra {}\n}", in: fips) == 0)
            #expect(Self.findings("extension FIPS {\n    public enum Zebra {}\n}", in: fips) == 0)
        }

        @Test func `the authority counts only at the standards layer`() {
            let unstated = Rule::Rule.Repository.Coordinate(name: "ietf-rfc-3986")
            #expect(Self.findings(Self.splice, in: unstated) == 1)
        }

        @Test func `a molecule owns the root its name starts with`() {
            let ring = Rule::Rule.Repository.Coordinate(name: "buffer-ring", kind: .atom)
            let json = Rule::Rule.Repository.Coordinate(name: "json", kind: .composition)
            let splice = "extension Buffer {\n    public enum Zebra {}\n}"
            #expect(Self.findings(splice, in: ring) == 0)
            #expect(Self.findings(splice, in: json) == 1)
        }

        @Test func `controls hold for repositories in the new form`() {
            let repos: [Rule::Rule.Repository.Coordinate] = [
                .init(name: "time", kind: .atom),
                .init(name: "buffer-linear", kind: .atom),
                .init(name: "ietf-rfc-3986", kind: .standard),
                .init(name: "picture-watercolor", kind: .composition),
            ]
            for repo in repos {
                for outcome in Lint.Rule.`cross package type splice`(in: repo).outcomes() {
                    #expect(outcome.holds, "\(repo.name): \(outcome)")
                }
            }
        }
    }
}
