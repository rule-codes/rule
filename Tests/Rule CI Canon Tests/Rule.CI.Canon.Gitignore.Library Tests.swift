#if Command
    import Foundation
    import Git
    import Rule
    import Testing

    @testable import Rule_CI_Canon

    extension Rule.CI.Canon.Gitignore {
        @Suite
        struct `Library Tests` {
            static let forbidden = ["!/NOTICE.md", "!**/*.docc/**/*.md"]

            @Test(arguments: [Class.package, .generator])
            func `the generated gitignore of a library admits no NOTICE.md and no DocC catalog`(_ kind: Class) throws {
                let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                let text = try String(contentsOf: root.appendingPathComponent(kind.canonPath.description), encoding: .utf8)
                let rendered = try Rule.CI.Canon.Gitignore.Render(canon: .init(text))(over: nil)
                let lines = rendered.split(separator: "\n").map(String.init)
                for line in Self.forbidden { #expect(!lines.contains(line)) }
            }
        }
    }
#endif
