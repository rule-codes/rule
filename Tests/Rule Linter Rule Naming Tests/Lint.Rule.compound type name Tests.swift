#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Package
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite
        struct `compound type name Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`compound type name Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`compound type name`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`compound type name Tests`.Unit {
        @Test
        func `struct FooBar is flagged`() {
            let source = "struct FooBar {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "compound type name")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `malformed rule declaration is flagged by its own bundle`() {
            let source = """
                extension Lint.Rule {
                    enum MalformedRule {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(findings.first?.identifier == "compound type name")
        }

        @Test
        func `enum FileDirectoryWalk is flagged`() {
            let source = "enum FileDirectoryWalk {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `class DirectoryWalk is flagged`() {
            let source = "class DirectoryWalk {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `actor NonBlockingSelector is flagged`() {
            let source = "actor NonBlockingSelector {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `protocol IteratorProtocol is flagged`() {
            let source = "protocol IteratorProtocol {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `acronym-prefix IOError is flagged`() {
            let source = "struct IOError {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `acronym-prefix URLPath is flagged`() {
            let source = "struct URLPath {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `multiple offending types are all flagged`() {
            let source = """
                struct FooBar {}
                enum FileSystem {}
                class HTTPClient {}
                """
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.count == 3)
        }
    }

    extension `Lint.Rule Tests`.`compound type name Tests`.`Edge Case` {
        @Test
        func `single-word struct Foo is NOT flagged`() {
            let source = "struct Foo {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `single-word enum Walk is NOT flagged`() {
            let source = "enum Walk {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `acronym URL is NOT flagged`() {
            let source = "struct URL {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `acronym UUID is NOT flagged`() {
            let source = "struct UUID {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `short acronym IO is NOT flagged`() {
            let source = "enum IO {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `stdlib-mirror AllSatisfy type is NOT flagged`() {
            let source = "enum AllSatisfy {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `spec namespace IETF.RFC.4122 is NOT flagged`() {
            let source = "enum RFC_4122 {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `spec namespace ISO_9945 is NOT flagged`() {
            let source = "enum ISO_9945 {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `package-scoped FooBar is NOT flagged`() {
            let source = "package struct FooBar {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `nested compound TypeBar inside outer is flagged`() {
            let source = """
                enum Outer {
                    struct InnerType {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `leading-underscore _BoxStorage is flagged`() {
            let source = "struct _BoxStorage {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `single uppercase F is NOT flagged`() {
            let source = "struct F {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension blocks do not introduce findings`() {
            let source = """
                extension FooBar {
                    func walk() {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `backticked struct name with internal compound shape is NOT flagged`() {
            let source = "struct `Sequence FlatMap Tests` {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `backticked sub-suite category name is NOT flagged`() {
            let source = "struct `Edge Case` {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `plain CamelCase struct name remains flagged after backtick exemption`() {
            let source = "struct FileDirectoryWalk {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `private enum UserCount is NOT flagged`() {
            let source = "private enum UserCount {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `fileprivate struct FooBar is NOT flagged`() {
            let source = "fileprivate struct FooBar {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `nested type inside private outer is NOT flagged`() {
            let source = """
                private enum Outer {
                    struct InnerType {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `public CamelCase remains flagged when private exemption does not apply`() {
            let source = "public struct FileDirectoryWalk {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `stdlib-method-mirror type names are exempt per API-NAME-003`() {
            let source = """
                extension Sequence {
                    public struct CompactMap<Base, Output> {}
                    public struct FlatMap<Base, Output> {}
                    public enum ForEach {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `compound type names NOT in stdlib-method-mirror dict are still flagged`() {
            let source = "public struct MapReduce {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`compound type name Tests`.`Edge Case` {
        @Test
        func `brand token OAuth is NOT flagged`() {
            let source = """
                extension GitHub.HTTP {
                    public enum OAuth: Sendable {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `brand token GitHub is NOT flagged`() {
            let source = """
                extension Identity.OAuth {
                    public struct GitHub: Sendable {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test(arguments: ["public enum CommonMark {}", "extension Apple { public enum DocC {} }"])
        func `brand tokens CommonMark and DocC are NOT flagged`(source: Swift::String) {
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `brand token OpenAI is NOT flagged`() {
            let source = "public enum OpenAI {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `brand token YouTube is NOT flagged`() {
            let source = """
                extension Google {
                    public enum YouTube {}
                }
                """
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `brand token IPv4 is NOT flagged`() {
            let source = "public enum IPv4 {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `brand-token-prefixed compound is still flagged`() {
            let source = "public struct GitHubClient {}"
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`compound type name Tests`.`Edge Case` {
        @Test
        func `bare Package swift filename is out of scan scope`() {
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(
                in: "struct FooBar {}",
                file: "Package.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `nested Package swift path is out of scan scope`() {
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(
                in: "struct FooBar {}",
                file: "Tests/Fixtures/Package.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `version-specific Package at swift manifest is out of scan scope`() {
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(
                in: "struct FooBar {}",
                file: "Package@swift-6.3.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `the same source in an ordinary file is still flagged`() {
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(
                in: "struct FooBar {}",
                file: "Sources/Core/FooBar.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `PackageInfo swift is NOT treated as a manifest`() {
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(
                in: "struct FooBar {}",
                file: "Sources/Core/PackageInfo.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `a directory segment named Package swift does NOT gate the file`() {
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(
                in: "struct FooBar {}",
                file: "Sources/Package.swift/FooBar.swift"
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`compound type name Tests`.`Edge Case` {
        @Test
        func `a framework name is compound unless the rule is given it`() {
            let parsed = Lint.Source.parsed(from: "public enum ZebraKit {}", file: "Sources/Core/ZebraKit.swift")
            #expect(Lint.Rule.`compound type name`.observe(parsed, .warning).findings.count == 1)
            #expect(Lint.Rule.`compound type name`(words: ["ZebraKit"]).observe(parsed, .warning).findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`compound type name Tests`.`Edge Case` {
        @Test
        func `the spelled-out root a package's name claims is found at the top level`() {
            let rule = Lint.Rule.`compound type name`.`sparing claimed root`(Package.Concept(Package.Name(_unchecked: "domain-name-system")))
            let root = Lint.Source.parsed(
                from: "public enum DomainNameSystem {}\npublic typealias DNS = DomainNameSystem",
                file: "Sources/Domain Name System/DomainNameSystem.swift"
            )
            #expect(rule.observe(root, .warning).findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`compound type name Tests`.Unit {
        @Test(arguments: ["PortableDocumentFormat", "InternetProtocol", "ElectronicPublication"])
        func `a top-level compound is flagged with the raw identifier advice`(name: String) {
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(
                in: "public enum \(name) {}",
                file: "Sources/Core/\(name).swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("raw identifier with spaces") == true)
        }

        @Test(arguments: ["Portable Document Format", "Internet Protocol", "Electronic Publication"])
        func `a top-level raw identifier with spaces is NOT flagged`(name: String) {
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(
                in: "public enum `\(name)` {}\npublic typealias Short = `\(name)`",
                file: "Sources/Core/\(name).swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a nested compound keeps the nesting advice`() {
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(
                in: "extension File { public struct DirectoryWalk {} }",
                file: "Sources/Core/File.swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("raw identifier with spaces") == false)
        }
    }

    extension `Lint.Rule Tests`.`compound type name Tests`.Unit {
        @Test(arguments: ["MessagePack", "LinkedIn"])
        func `brand tokens MessagePack and LinkedIn are NOT flagged`(brand: Swift::String) {
            let findings = `Lint.Rule Tests`.`compound type name Tests`.findings(in: "public enum \(brand) {}")
            #expect(findings.isEmpty, "\(brand)")
        }
    }
#endif
