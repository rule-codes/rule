import Institute_Model
import Lint
import Linter_Rules_Test_Support
import Package
import Testing

@testable import Institute_Linter_Rule_Architecture

extension Lint.Rule {
    @Suite struct Phrasing {
        @Test func `capability before noun controls hold`() {
            for outcome in Lint.Rule.`capability before noun`.outcomes() {
                #expect(outcome.holds, "\(outcome)")
            }
            let formatterRepo = Institute.Repository.Coordinate(organization: .`swift-atoms`, name: "swift-formatter")
            for outcome in Lint.Rule.`capability before noun`(in: formatterRepo).outcomes() {
                #expect(outcome.holds, "\(outcome)")
            }
        }

        @Test func `cross package type splice controls hold`() {
            for outcome in Lint.Rule.`cross package type splice`.outcomes() {
                #expect(outcome.holds, "\(outcome)")
            }
            let repos: [Institute.Repository.Coordinate] = [
                .init(organization: .`swift-atoms`, name: "swift-time"),
                .init(organization: .`swift-molecules`, name: "swift-buffer-linear"),
                .init(organization: .`swift-compositions`, name: "swift-picture-watercolor"),
                .init(organization: .`swift-compositions`, name: "swift-picture"),
                .init(organization: .`swift-linux-foundation`, name: "swift-linux-standard"),
                .init(organization: .`swift-compositions`, name: "swift-motion-reel"),
                .init(organization: .`swift-compositions`, name: "swift-transcript-heard"),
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
            let named = Institute.Repository.Coordinate(
                organization: .`swift-compositions`,
                name: "swift-transcript-dictation"
            )
            let other = Institute.Repository.Coordinate(organization: .`swift-compositions`, name: "swift-picture")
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
            let repos: [Institute.Repository.Coordinate] = [
                .init(organization: .`swift-atoms`, name: "swift-package"),
                .init(organization: .`swift-atoms`, name: "swift-file-system"),
                .init(organization: .`swift-molecules`, name: "swift-buffer-linear"),
                .init(organization: .`swift-compositions`, name: "swift-json"),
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
            let owner = Institute.Repository.Coordinate(organization: .`swift-atoms`, name: "swift-file-system")
            #expect(Lint.Rule.`top level type owner`(in: owner).observe(spaced, .warning).findings.isEmpty)

            let splice = "extension Picture {\n    public enum Watercolor {}\n}"
            let file = "/workspace/repo/Sources/Picture Watercolor/Picture.Watercolor.swift"
            let dotted = Institute.Repository.Coordinate(organization: .`swift-compositions`, name: "swift-picture.watercolor")
            let other = Institute.Repository.Coordinate(organization: .`swift-compositions`, name: "swift-picture.gouache")
            #expect(
                Lint.Rule.`cross package type splice`(in: dotted)
                    .observe(Lint.Source.parsed(from: splice, file: file), .warning).findings.isEmpty
            )
            #expect(
                Lint.Rule.`cross package type splice`(in: other)
                    .observe(Lint.Source.parsed(from: splice, file: file), .warning).findings.count == 1
            )
        }

        @Test func `domain nesting depth controls hold`() {
            for outcome in Lint.Rule.`domain nesting depth`.outcomes() {
                #expect(outcome.holds, "\(outcome)")
            }
            for outcome in Lint.Rule.`product domain nesting depth`.outcomes() {
                #expect(outcome.holds, "\(outcome)")
            }
            let standardRepo = Institute.Repository.Coordinate(organization: .`swift-iso`, name: "swift-iso-9945")
            for outcome in Lint.Rule.`domain nesting depth`(in: standardRepo).outcomes() {
                #expect(outcome.holds, "\(outcome)")
            }
        }
    }
}

extension Lint.Rule {
    @Suite struct `Phrasing in rule-codes` {
        static let splice = "extension RFC {\n    public enum Zebra {}\n}"
        static let file = "/workspace/repo/Sources/Owner/Owner.swift"

        static func findings(_ source: Swift::String, in repository: Institute.Repository.Coordinate) -> Swift::Int {
            Lint.Rule.`cross package type splice`(in: repository)
                .observe(Lint.Source.parsed(from: source, file: file), .warning).findings.count
        }

        @Test func `a standards package's authority is the first word of its name`() {
            let rfc = Institute.Repository.Coordinate(organization: .`rule-codes`, name: "ietf-rfc-3986", layer: .standards)
            let github = Institute.Repository.Coordinate(organization: .`rule-codes`, name: "github-standard", layer: .standards)
            #expect(Self.findings(Self.splice, in: rfc) == 0)
            #expect(Self.findings(Self.splice, in: github) == 1)
            let windows = Institute.Repository.Coordinate(
                organization: .`rule-codes`,
                name: "microsoft-windows-32",
                layer: .standards
            )
            #expect(Self.findings("extension Windows {\n    public enum Zebra {}\n}", in: windows) == 0)
            let units = Institute.Repository.Coordinate(
                organization: .`rule-codes`,
                name: "bipm-international-system-of-units",
                layer: .standards
            )
            #expect(Self.findings("extension SI {\n    public enum Zebra {}\n}", in: units) == 0)
        }

        @Test func `the authority counts only at the standards layer`() {
            let unstated = Institute.Repository.Coordinate(organization: .`rule-codes`, name: "ietf-rfc-3986")
            #expect(Self.findings(Self.splice, in: unstated) == 1)
        }

        @Test func `a molecule owns the root its name starts with`() {
            let ring = Institute.Repository.Coordinate(organization: .`rule-codes`, name: "buffer-ring", layer: .molecules)
            let json = Institute.Repository.Coordinate(organization: .`rule-codes`, name: "json", layer: .compositions)
            let splice = "extension Buffer {\n    public enum Zebra {}\n}"
            #expect(Self.findings(splice, in: ring) == 0)
            #expect(Self.findings(splice, in: json) == 1)
        }

        @Test func `controls hold for repositories in the new form`() {
            let repos: [Institute.Repository.Coordinate] = [
                .init(organization: .`rule-codes`, name: "time", layer: .atoms),
                .init(organization: .`rule-codes`, name: "buffer-linear", layer: .molecules),
                .init(organization: .`rule-codes`, name: "ietf-rfc-3986", layer: .standards),
                .init(organization: .`rule-codes`, name: "picture-watercolor", layer: .compositions),
            ]
            for repo in repos {
                for outcome in Lint.Rule.`cross package type splice`(in: repo).outcomes() {
                    #expect(outcome.holds, "\(repo.name): \(outcome)")
                }
            }
        }
    }
}
