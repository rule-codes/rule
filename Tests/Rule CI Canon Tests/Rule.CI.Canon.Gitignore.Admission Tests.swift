#if Command
    import Foundation
    import Git
    import Rule
    import Rule_Repository_Policy
    import Testing

    @testable import Rule_CI_Canon

    extension Rule.CI.Canon.Gitignore {
        @Suite
        struct `Admission Tests` {
            static let paths = [
                "Sources/A/A.swift", "Sources/A/Resources/data.json", "Sources/A/Doc.docc/A.md",
                "Sources/A Shims/shim.c", "Sources/A Shims/include/shim.h", "Sources/A/shim.c",
                "Tests/A Tests/A.swift", "Tests/A Tests/script.py",
                "Sources/A/Migrations.lock", "Sources/A Schema/Migrations.lock", "Sources/A Schema/a.lock",
                "Tests/A Tests/Migrations.lock", "Migrations.lock",
                "Scripts/run.sh", ".swiftlint.yml", ".swift-format",
                ".editorconfig", ".env.example", "canon/a.txt", "Makefile",
                "README.md", "LICENSE.md", "LICENSE-COMMERCIAL.md", "Package.swift", ".spi.yml", ".github/FUNDING.yml",
                ".github/workflows/ci.yml", ".github/dependabot.yml",
            ]

            @Test(.timeLimit(.minutes(1)), arguments: [Class.package, .generator])
            func `a canon tracks what FILE-KIND-001 admits and no other kind`(_ kind: Class) throws {
                let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                let text = try String(contentsOf: root.appendingPathComponent(kind.canonPath.description), encoding: .utf8)
                let rendered = try Rule.CI.Canon.Gitignore.Render(canon: .init(text))(over: nil)
                let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                defer { try? FileManager.default.removeItem(at: directory) }
                try rendered.write(to: directory.appendingPathComponent(".gitignore"), atomically: true, encoding: .utf8)
                try Self.git(["init", "-q"], in: directory)
                for path in Self.paths {
                    let ignored = try Self.git(["check-ignore", "-q", "--no-index", path], in: directory) == 0
                    let admitted = Rule.Repository.Policy.Tracked.findings(in: [Git.Path(stringLiteral: path)], class: "atom").isEmpty
                    #expect(ignored != admitted, "\(path): ignored \(ignored), admitted \(admitted)")
                }
            }

            static let forked = [
                "LICENSE", "LICENSE-MIT", "LICENSE-APACHE", "NOTICE", "Fork Tests/A.swift",
                "Sources/A/A.cpp", "Sources/A/A.swift.gyb", "Sources/A/Documentation.docc/A.md",
                "Tests/A Tests/__Fixtures__/a.png", "utils/gyb.py", ".editorconfig",
            ]

            @Test(.timeLimit(.minutes(1)))
            func `the fork canon tracks what a fork holds and no build output`() throws {
                let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                let text = try String(contentsOf: root.appendingPathComponent(Class.fork.canonPath.description), encoding: .utf8)
                let rendered = try Rule.CI.Canon.Gitignore.Render(canon: .init(text))(over: nil)
                let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                defer { try? FileManager.default.removeItem(at: directory) }
                try rendered.write(to: directory.appendingPathComponent(".gitignore"), atomically: true, encoding: .utf8)
                try Self.git(["init", "-q"], in: directory)
                for path in Self.forked {
                    #expect(try Self.git(["check-ignore", "-q", "--no-index", path], in: directory) == 1, "\(path)")
                }
                for path in [".build/a", ".swiftpm/a", "Package.resolved", ".DS_Store"] {
                    #expect(try Self.git(["check-ignore", "-q", "--no-index", path], in: directory) == 0, "\(path)")
                }
            }

            static let product = [
                "Sources/A Schema/Migrations.lock", "Sources/A Schema/Search.sqlite.lock", "Sources/A/Migrations.lock",
                "Sources/A Test Support/Fixtures/day.xml", "Sources/A Guidance/Texts/a/SKILL.md",
                "Sources/A Guidance/Texts/a/references/b.md", "Tests/A Tests/Migrations.lock", "rule-a-server/Package.swift",
                ".gitattributes", "a-release/Package.swift", "a-release/Sources/a-release/main.swift",
                "Sources/A Content/Posts/a.md",
            ]

            @Test(.timeLimit(.minutes(1)))
            func `the product canon tracks the data its Swift reads and no other file`() throws {
                let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                let text = try String(contentsOf: root.appendingPathComponent(Class.product.canonPath.description), encoding: .utf8)
                let rendered = try Rule.CI.Canon.Gitignore.Render(canon: .init(text))(over: nil)
                let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                defer { try? FileManager.default.removeItem(at: directory) }
                try rendered.write(to: directory.appendingPathComponent(".gitignore"), atomically: true, encoding: .utf8)
                try Self.git(["init", "-q"], in: directory)
                for path in Self.product {
                    #expect(try Self.git(["check-ignore", "-q", "--no-index", path], in: directory) == 1, "\(path)")
                }
                for path in ["Sources/A/a.lock", "Sources/A/day.xml", "Sources/A Test Support/day.xml", "Sources/A/Texts/a.md", "a-release/Package.resolved"] {
                    #expect(try Self.git(["check-ignore", "-q", "--no-index", path], in: directory) == 0, "\(path)")
                }
            }

            static let account = [
                (
                    Class.profile,
                    [
                        "profile/README.md", "README.md", "CODE_OF_CONDUCT.md", "CONTRIBUTING.md",
                        "PULL_REQUEST_TEMPLATE.md", "SECURITY.md", ".github/ISSUE_TEMPLATE/bug.yml",
                        ".github/pull_request_template.md", "inventory.json", "metadata.yaml", "orgs.yaml",
                        "brand/a.png", "brand/a.svg",
                    ],
                    [
                        "notes.md", "profile/notes.md", "Makefile", "Sources/A/A.swift", ".cache/a", "profile/.cache/a",
                        "other.json", "brand/notes.md", "brand/a.sketch", "brand/.cache/a.png",
                    ]
                ),
                (
                    Class.reproducers,
                    [
                        "swift-issue-a/ISSUE", "swift-issue-a/Sources/Reproducer/Crash.swift.txt", "records/issue-1.md",
                        "reduction/cases/a/command", "Tooling/Package.swift", "UPSTREAM-PROCEDURE.md", "README.md",
                    ],
                    ["notes.md", "Sources/A/A.swift", "swift-issue-a/.build/a", "Tooling/.build/a", "Package.resolved"]
                ),
                (
                    Class.legal,
                    ["README.md", "terms.en.md", "terms.nl.md", "privacy.en.md", "privacy.nl.md"],
                    ["terms.pdf", "Sources/A/A.swift", "drafts/terms.md", ".cache/a"]
                ),
                (
                    Class.tap,
                    ["README.md", "Casks/.gitkeep", "Casks/a.rb", "Formula/a.rb", ".github/workflows/ci.yml"],
                    ["notes.md", "Casks/a.dmg", "Sources/A/A.swift", "Casks/.cache/a.rb"]
                ),
                (
                    Class.skills,
                    ["README.md", "a/SKILL.md", "a/catalogue.md", "a/references/b.md", ".github/metadata.yaml"],
                    ["notes.md", "a/notes.md", "Makefile", ".cache/SKILL.md", "a/.cache/SKILL.md"]
                ),
                (
                    Class.dotfiles,
                    [
                        "README.md", ".gitmodules", "bootstrap", "zshrc", "bin/a", "claude/CLAUDE.md", "skills/a/SKILL.md",
                        "write-guard/Package.swift", "xcode-plugin/.claude-plugin/marketplace.json",
                    ],
                    [
                        "secrets", ".env", "claude/memory/a", "claude/.cache/a", "bin/a.tmp.1", "write-guard/.build/a",
                        "write-guard/Package.resolved", "xcode-plugin/claude",
                    ]
                ),
            ]

            @Test(.timeLimit(.minutes(1)), arguments: account)
            func `a canon for a repository that is no package tracks its files and no other`(
                _ kind: Class,
                tracked: [Swift.String],
                ignored: [Swift.String]
            ) throws {
                let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                let text = try String(contentsOf: root.appendingPathComponent(kind.canonPath.description), encoding: .utf8)
                let rendered = try Rule.CI.Canon.Gitignore.Render(canon: .init(text))(over: nil)
                let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                defer { try? FileManager.default.removeItem(at: directory) }
                try rendered.write(to: directory.appendingPathComponent(".gitignore"), atomically: true, encoding: .utf8)
                try Self.git(["init", "-q"], in: directory)
                for path in tracked {
                    #expect(try Self.git(["check-ignore", "-q", "--no-index", path], in: directory) == 1, "\(path)")
                }
                for path in ignored {
                    #expect(try Self.git(["check-ignore", "-q", "--no-index", path], in: directory) == 0, "\(path)")
                }
            }

            @discardableResult
            static func git(_ arguments: [String], in directory: URL) throws -> Int32 {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
                process.arguments = ["git"] + arguments
                process.currentDirectoryURL = directory
                try process.run()
                process.waitUntilExit()
                return process.terminationStatus
            }
        }
    }
#endif
