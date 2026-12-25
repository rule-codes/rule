#if Command
    import File_System
    import Rule
    import Rule_Source
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Fork.Own Tests` {
        @Test(arguments: ["Sources", "Source", "src", "srcs"])
        func `a package's sources are read from each folder SwiftPM looks in`(folder: Swift.String) throws {
            let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-own-tests", key: folder, suffix: "")
            let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-own-root-"))
            defer { try? root.delete.recursive() }
            try Rule.Application.Compose.make("\(root.path)/\(folder)/Library")
            try Rule.Application.Compose.make("\(root.path)/Tests")
            try Rule.Application.Compose.write("public import Foundation\n", at: "\(root.path)/\(folder)/Library/A.swift")
            try Rule.Application.Compose.write("", at: "\(root.path)/Tests/B.swift")

            let files = try Rule.Application.Fork.Own.sources(of: "\(root.path)")

            #expect(files.map(\.path) == ["\(folder)/Library/A.swift"])
            #expect(Rule.Source.Surface.upstream(of: files).imports == ["Library": ["Foundation"]])
        }
    }
#endif
