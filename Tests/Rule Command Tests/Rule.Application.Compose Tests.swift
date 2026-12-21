import File_System
import Package_Manager
import Package_Manager_Model
import Rule
import Rule_Composition
import Testing

@testable import Rule_Command

extension Rule.Application.Compose {
    @Suite struct Test {
        static func member(
            _ name: Package.Name,
            depending names: [Swift.String] = []
        )
            -> Rule.Composition.Member
        {
            .init(
                name: name,
                checkout: File.Directory("/checkouts/\(name)"),
                entries: ["Package.swift", "Sources"],
                manifest: .init(
                    name: "\(name)",
                    toolsVersion: .init(major: 6, minor: 4, patch: 0),
                    dependencies: names.map {
                        .init(source: .fileSystem(identity: .init($0), path: "/checkouts/\($0)"))
                    },
                    targets: [.init(name: .init(_unchecked: "\(name) target"), kind: .regular)]
                )
            )
        }

        @Test
        func
            `a member that cannot find the module of a failed member is not built; one that fails alone is red`()
        {
            let members = [
                Self.member("atom"), Self.member("molecule", depending: ["atom"]), Self.member("other"),
            ]
            var build = Rule.Application.Compose.Build()
            build.absorb(
                [
                    .init(
                        member: "molecule",
                        inTests: false,
                        message:
                            "molecule/Sources/M.swift:1:8: error: Unable to resolve module dependency: 'Atom'"
                    ),
                    .init(
                        member: "atom",
                        inTests: false,
                        message: "atom/Sources/A.swift:1:21: error: cannot convert value"
                    ),
                    .init(
                        member: "other",
                        inTests: false,
                        message: "other/Sources/O.swift:1:8: error: Unable to resolve module dependency: 'Gone'"
                    ),
                ],
                among: members
            )
            #expect(
                build.verdicts.map { "\($0.member) \($0.state.rawValue)" }.sorted() == [
                    "atom red", "molecule notbuilt", "other red",
                ]
            )
            #expect(build.removed == ["atom", "molecule", "other"])
        }

        @Test func `a member whose tests fail stays, without its tests`() {
            let members = [Self.member("atom"), Self.member("molecule", depending: ["atom"])]
            var build = Rule.Application.Compose.Build()
            build.absorb(
                [.init(member: "atom", inTests: true, message: "atom/Tests/T.swift:1:1: error: x")],
                among: members
            )
            #expect(build.removed.isEmpty)
            #expect(build.untested == ["atom"])
            #expect(build.kept(members).map(\.tested) == [false, true])
        }

        @Test func `xcodebuild's failed commands name one project each`() {
            let output = """
                ** TEST BUILD FAILED **

                The following build commands failed:
                \tSwiftCompile normal arm64 (in target 'B' from project 'dep')
                \tSwiftEmitModule normal arm64 Emitting\\ module\\ for\\ B (in target 'B' from project 'dep')
                \tLd /dd/Build/Products/Debug/Tool normal (in target 'Tool' from project 'tool kit')
                (3 failures)
                \tSwiftCompile normal arm64 (in target 'Late' from project 'late')
                """
            let found = Rule.Application.Compose.failedCommands(in: output)
            #expect(found.map(\.project) == ["dep", "tool kit"])
            #expect(found.first?.command == "SwiftCompile normal arm64 (in target 'B' from project 'dep')")
        }
    }
}
