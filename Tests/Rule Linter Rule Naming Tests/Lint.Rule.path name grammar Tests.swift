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
        struct `path name grammar Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String
        ) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`path name grammar`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.Unit {
        @Test
        func `concatenated directory under Sources is flagged`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Command {}",
                file: "Sources/RuleArchitectureCLI/Command.swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.identifier == "path name grammar")
            #expect(findings.first?.message.contains("RuleArchitectureCLI") == true)
        }

        @Test(arguments: ["Sources/CommonMark/CommonMark.Parser.swift", "Sources/Apple DocC/Apple.DocC.swift"])
        func `a directory named with a brand token is not flagged`(file: Swift::String) {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(in: "enum Probe {}", file: file)
            #expect(findings.isEmpty)
        }

        @Test
        func `concatenated directory under Tests is flagged`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Probe {}",
                file: "Tests/RuleApplicationTests/Probe.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `concatenated basename segment naming a type declared elsewhere is flagged`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "extension RuleArchitectureCLI { struct Command {} }",
                file: "Sources/Rule Application/RuleArchitectureCLI.Command.swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("file name segment") == true)
        }

        @Test
        func `a repeated compound segment is reported once`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "extension PaymentMethods { struct PaymentMethods {} }",
                file: "Sources/Payments/PaymentMethods.PaymentMethods.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `file named after the escaped type path it declares is left to compound type name`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "extension ISO.`8825` { public enum EncodingRules {} }",
                file: "Sources/ISO 8825/ISO.8825.EncodingRules.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `file named after the escaped test suite it declares is left to compound type name`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "enum `ISO.8824.GeneralizedTime Tests` {}",
                file: "Tests/ISO 8825 Tests/ISO.8824.GeneralizedTime Tests.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `file named after the compound type it declares is left to compound type name`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct PaymentMethods {}",
                file: "Sources/Payments/PaymentMethods.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `spaced directory and dotted basename are permitted`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "extension Rule { struct Application {} }",
                file: "Sources/Rule Application/Rule.Application.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `spaced test target directory with Tests suffix is permitted`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Probe {}",
                file: "Tests/Rule Linter Rule Naming Tests/Probe.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `multi word spaced directory is permitted`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct CLI {}",
                file: "Sources/Rule Architecture CLI/CLI.swift"
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.`Edge Case` {
        @Test
        func `bare filename without a directory is out of surface`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Fixture {}",
                file: "Fixture.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `docc catalogue directory is exempt`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Snippet {}",
                file: "Sources/Rule Application/RuleApplication.docc/Snippet.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `canonical dot snapshots directory is exempt`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Fixture {}",
                file: "Tests/Rule Application Snapshot Tests/.snapshots/Fixture.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `legacy snapshots directory is flagged`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Fixture {}",
                file: "Tests/Rule Application Snapshot Tests/__Snapshots__/Fixture.swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.identifier == "path name grammar")
            #expect(findings.first?.message.contains(".snapshots") == true)
        }

        @Test
        func `snapshot directory case near miss is flagged`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Fixture {}",
                file: "Tests/Rule Application Snapshot Tests/.Snapshots/Fixture.swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains(".Snapshots") == true)
        }

        @Test
        func `nested test package path is covered after its Tests root`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Probe {}",
                file: "swift-example/Tests/ExampleSnapshotTests/Probe.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `file outside Sources and Tests is out of surface`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct FooBar {}",
                file: "Plugins/BadPluginName/Plugin.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `extension only file with descriptive basename is recorded residue`() {
            let source = """
                import SwiftSyntax
                extension Lint.Rule {
                  public static let example = 1
                }
                internal final class NamingExampleVisitor: SyntaxVisitor {}
                """
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: source,
                file: "Sources/Rule Linter Rule Naming/Lint.Rule.Naming.CompoundType.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `conformance suffix after plus is not policed`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "extension Array { struct Dynamic {} }",
                file: "Sources/Collections/Array.Dynamic+CustomStringConvertible.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `brand token directory is exempt through the shared predicate`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Client {}",
                file: "Sources/GitHub Client/Client.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `mismatched but grammatical basename is 006's surface not this rule's`() {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "struct Right {}",
                file: "Sources/Rule Application/Wrong.swift"
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.`Edge Case` {
        @Test
        func `a framework name is concatenated unless the rule is given it`() {
            let parsed = Lint.Source.parsed(from: "struct A {}", file: "Sources/Reader ZebraKit/A.swift")
            #expect(!Lint.Rule.`path name grammar`.observe(parsed, .warning).findings.isEmpty)
            #expect(Lint.Rule.`path name grammar`(words: ["ZebraKit"]).observe(parsed, .warning).findings.isEmpty)
        }

        @Test
        func `a given word run into another word is still concatenated`() {
            let parsed = Lint.Source.parsed(from: "struct A {}", file: "Sources/ReaderSwiftUI/A.swift")
            #expect(!Lint.Rule.`path name grammar`(words: ["SwiftUI"]).observe(parsed, .warning).findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.`Edge Case` {
        @Test(arguments: [
            "Tests/Random Tests/Swift.RandomNumberGenerator Tests.swift",
            "Tests/Collection Tests/Swift.ArraySlice Tests.swift",
            "Sources/Random/Swift.SystemRandomNumberGenerator.swift",
        ])
        func `the segment after Swift names a standard library type and reads as one word`(file: Swift::String) {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(in: "struct Fixture {}", file: file)
            #expect(findings.isEmpty, "\(file)")
        }

        @Test(arguments: [
            "Tests/Random Tests/RandomNumberGenerator Tests.swift",
            "Tests/Random Tests/Swift.Array.RandomNumberGenerator Tests.swift",
            "Tests/Random Tests/Domain.RandomNumberGenerator Tests.swift",
        ])
        func `a compound segment that does not follow Swift is still flagged`(file: Swift::String) {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(in: "struct Fixture {}", file: file)
            #expect(findings.count == 1, "\(file)")
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.`Edge Case` {
        @Test
        func `a file name may start with the spelled-out root a package's name claims`() {
            let rule = Lint.Rule.`path name grammar`.`sparing claimed root`(Package.Concept(Package.Name(_unchecked: "domain-name-system")))
            let extending = "extension DomainNameSystem { public enum Resolver {} }"
            let root = Lint.Source.parsed(from: extending, file: "Sources/Domain Name System/DomainNameSystem.Resolver.swift")
            #expect(rule.observe(root, .warning).findings.isEmpty)
            let later = Lint.Source.parsed(from: extending, file: "Sources/Domain Name System/DomainNameSystem.ResolverCache.swift")
            #expect(rule.observe(later, .warning).findings.count == 1)
            let runInto = Lint.Source.parsed(from: extending, file: "Sources/Domain Name System/DomainNameSystemResolver.swift")
            #expect(rule.observe(runInto, .warning).findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.Unit {
        @Test(arguments: ["MessagePack", "LinkedIn"])
        func `brand tokens MessagePack and LinkedIn name a module folder and a file`(brand: Swift::String) {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "public enum \(brand) {}",
                file: "Sources/\(brand) HTTP Client/\(brand).swift"
            )
            #expect(findings.isEmpty, "\(brand)")
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.`Edge Case` {
        @Test(arguments: ["Clock QuartzCore", "Clock Quartz Core", "Picture SwiftUI"])
        func `a platform adapter target directory`(name: Swift::String) {
            let findings = `Lint.Rule Tests`.`path name grammar Tests`.findings(
                in: "enum Probe {}",
                file: "Sources/\(name)/Probe.swift"
            )
            #expect(findings.count == (name == "Clock QuartzCore" ? 1 : 0))
        }
    }

    extension `Lint.Rule Tests`.`path name grammar Tests`.`Edge Case` {
        @Test(arguments: [
            ("Clip.BlockQuote.Element Tests", "Clip.BlockQuote.Element", 0),
            ("Clip.BlockQuote.Element+Clip.View Tests", "Clip.BlockQuote.Element+Clip.View", 0),
            ("Clip.BlockQuote.Element Tests", "Clip.Quote", 1),
        ])
        func `a test file may spell the name of the source file it tests`(test: Swift::String, source: Swift::String, count: Swift::Int) {
            let tested = "@Suite struct `\(test)` {}"
            let file = "Tests/Fixture Tests/\(test).swift"
            let control = Lint.Rule.Control(
                id: "probe",
                source: tested,
                path: Path::Path(stringLiteral: file),
                expectation: .clean,
                files: [Path::Path(stringLiteral: "Sources/Fixture/\(source).swift"): "extension Clip {}"]
            )
            let parsed = Lint.Source.parsed(
                from: tested,
                file: Lint.Source.Name(file),
                path: Path::Path(stringLiteral: file),
                index: control.index(tree: Parser.parse(source: tested)) { Parser.parse(source: $0) }
            )
            #expect(Lint.Rule.`path name grammar`.observe(parsed, .warning).findings.count == count, "\(test)")
        }
    }
#endif
