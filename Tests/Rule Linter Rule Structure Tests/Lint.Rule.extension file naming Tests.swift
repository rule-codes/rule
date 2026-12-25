#if Command
    import Lint
    import Lint_Place
    import Path
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Structure

    extension `Lint.Rule Tests` {
        @Suite
        struct `extension file naming Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`extension file naming Tests` {
        static func findings(in source: String, file: String) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`extension file naming`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`extension file naming Tests`.Unit {
        @Test
        func `conformance-adding extension in a file named for no type fires`() {
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: "extension Iterator: Iterating {}",
                file: "Sources/X/Wrong.swift"
            )
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "extension file naming")
                #expect(findings[0].message.contains("Iterator+Iterating.swift"))
            }
        }

        @Test
        func `a standard-library protocol after a plus sign is lawful`() {
            let source = "extension Iterator: Sendable {}"
            #expect(`Lint.Rule Tests`.`extension file naming Tests`.findings(in: source, file: "Sources/X/Iterator+Sendable.swift").isEmpty)
            #expect(`Lint.Rule Tests`.`extension file naming Tests`.findings(in: source, file: "Sources/X/Iterator.swift").isEmpty)
        }

        @Test
        func `a module-qualified standard-library protocol after a plus sign is lawful`() {
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: "extension Iterator: Swift.Hashable { func hash(into hasher: inout Hasher) {} }",
                file: "Sources/X/Iterator+Hashable.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `several standard-library conformances are lawful under the name of one of them`() {
            let source = """
                extension Iterator: Sendable {}
                extension Iterator: Equatable {}
                """
            #expect(`Lint.Rule Tests`.`extension file naming Tests`.findings(in: source, file: "Sources/X/Iterator+Sendable.swift").isEmpty)
            #expect(`Lint.Rule Tests`.`extension file naming Tests`.findings(in: source, file: "Sources/X/Iterator+Equatable.swift").isEmpty)
            #expect(`Lint.Rule Tests`.`extension file naming Tests`.findings(in: source, file: "Sources/X/Iterator+Hashable.swift").count == 1)
        }

        @Test
        func `any protocol of a conformance list may name the file`() {
            let source = "extension Iterator: Sendable, Iterating {}"
            let namedForStdlib = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/X/Iterator+Sendable.swift"
            )
            #expect(namedForStdlib.isEmpty)
        }

        @Test
        func `where-clause discriminated extension with wrong basename fires`() {
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: "extension Iterator where Element: Comparable {}",
                file: "Sources/X/Iterator.swift"
            )
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].message.contains("Iterator where <discriminator>.swift"))
            }
        }

        @Test
        func `member-only extension file with a topic segment fires`() {
            let source = """
                extension Iterator {
                    func next() -> Element? { nil }
                }
                """
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/X/Iterator+Iteration.swift"
            )
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].message.contains("'Iterator.swift'"))
            }
        }

        @Test
        func `mixed-base extension file fires`() {
            let source = """
                extension Iterator {
                    func next() -> Element? { nil }
                }
                extension Cursor {
                    func advance() {}
                }
                """
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/X/Wrong.swift"
            )
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].message.contains("mixes extensions on different base types"))
            }
        }

        @Test
        func `mixed-base file with a sugared extended type is still detected`() {
            let source = """
                extension [Int] {
                    var doubled: [Int] { self }
                }
                extension Iterator {
                    func next() -> Element? { nil }
                }
                """
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/X/Wrong.swift"
            )
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].message.contains("mixes extensions on different base types"))
            }
        }

        @Test
        func `sugared first extended type does not exempt a misnamed remainder`() {
            let source = """
                extension [Int] {
                    var doubled: [Int] { self }
                }
                extension Cursor {
                    func advance() {}
                }
                """
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/X/Wrong.swift"
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`extension file naming Tests`.Unit {
        @Test
        func `conformance-adding extension with correct plus segment is permitted`() {
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: "extension Iterator: Iterating {}",
                file: "Sources/X/Iterator+Iterating.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `stdlib conformance alongside a non-stdlib one accepts the non-stdlib name`() {
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: "extension Iterator: Sendable, Iterating {}",
                file: "Sources/X/Iterator+Iterating.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `stdlib conformance extension next to a member-only extension is the type's own file`() {
            let source = """
                extension Iterator: Sendable {}
                extension Iterator {
                    func next() -> Element? { nil }
                }
                """
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/X/Iterator.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `module-qualified conformance accepts the leaf-component basename`() {
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: "extension Array.Dynamic: Rule.Iterating {}",
                file: "Sources/X/Array.Dynamic+Iterating.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `module-qualified conformance basename still fires when genuinely wrong`() {
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: "extension Array.Dynamic: Rule.Iterating {}",
                file: "Sources/X/Array.Dynamic+Cursoring.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `file outside Sources is out of scope`() {
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: "extension Iterator: Sendable {}",
                file: "Benchmarks/X/Wrong.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `where-clause discriminated extension with correct shape is permitted`() {
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: "extension Iterator where Element: Comparable {}",
                file: "Sources/X/Iterator where Element Comparable.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `member-only extension in the type's own file is permitted`() {
            let source = """
                extension Iterator {
                    func next() -> Element? { nil }
                }
                """
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/X/Iterator.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `generic specialisation extension keeps its arguments in the basename`() {
            let source = """
                extension Binding<Reminder> {
                    func dueOn() -> Binding<Bool> { fatalError() }
                }
                """
            #expect(
                `Lint.Rule Tests`.`extension file naming Tests`.findings(
                    in: source,
                    file: "Sources/X/Binding<Reminder>.swift"
                ).isEmpty
            )
            #expect(
                `Lint.Rule Tests`.`extension file naming Tests`.findings(
                    in: source,
                    file: "Sources/X/Binding.swift"
                ).isEmpty
            )
            #expect(
                `Lint.Rule Tests`.`extension file naming Tests`.findings(
                    in: source,
                    file: "Sources/X/Binding<Int>.swift"
                ).count == 1
            )
        }

        @Test(arguments: [("Bool?", "Optional"), ("[(Bool?, Bool?)]", "Array"), ("[Int: Bool?]", "Dictionary")])
        func `an extension of a type spelled with sugar gets a file name that Windows admits`(type: String, name: String) {
            let source = "extension \(type) { func shown() {} }"
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(in: source, file: "Sources/X/Wrong.swift")
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("'\(name).swift'") == true)
            #expect(windowsPathNameRefusal("Sources/X/\(name).swift") == nil)
            #expect(`Lint.Rule Tests`.`extension file naming Tests`.findings(in: source, file: "Sources/X/\(name).swift").isEmpty)
        }

        @Test
        func `a conversion after a plus sign is a finding`() {
            let source = """
                extension Algebra.Magma {
                    init(_ group: Algebra.Group<Element>) {}
                }
                """
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/Algebra Group/Algebra.Group+Algebra.Magma.swift"
            )
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].message.contains("'Algebra.Magma.swift'"))
            }
        }

        @Test
        func `a nested conversion after a plus sign is a finding`() {
            let source = """
                extension Algebra.Monoid.Commutative {
                    init(_ group: Algebra.Group<Element>.Abelian) {}
                }
                """
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/Algebra Group/Algebra.Group.Abelian+Algebra.Monoid.Commutative.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `reversed name without matching conversion input is rejected`() {
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: "extension Algebra.Magma { func combine() {} }",
                file: "Sources/Algebra Group/Algebra.Group+Algebra.Magma.swift"
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`extension file naming Tests`.`Edge Case` {
        @Test
        func `platform-conditional type with unconditional extension is NOT misclassified`() {
            let source = """
                #if os(macOS)
                public struct Iterator {}
                #endif

                extension Iterator {
                    public var count: Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/X/Wrong.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        // swiftlint:disable:next function_name_whitespace
        func
            `conditional conformance restated on a conditional extension classifies as conformance-adding`()
        {
            let source = "extension Iterator: Iterating where Element: Comparable {}"
            let matching = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/X/Iterator+Iterating.swift"
            )
            #expect(matching.isEmpty)

            let whereShaped = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/X/Iterator where Element Comparable.swift"
            )
            #expect(whereShaped.count == 1)
            if whereShaped.count == 1 {
                #expect(whereShaped[0].message.contains("+Iterating.swift"))
            }
        }

        @Test
        func `multiple conformances in one file - matching any added conformance satisfies the rule`() {
            let source = """
                extension Iterator: Iterating {}
                extension Iterator: Cursoring {}
                """
            let iterating = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/X/Iterator+Iterating.swift"
            )
            #expect(iterating.isEmpty)

            let cursoring = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/X/Iterator+Cursoring.swift"
            )
            #expect(cursoring.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`extension file naming Tests`.Unit {
        @Test
        func `a file that declares its own type is judged`() {
            let source = """
                struct Iterator {}
                extension Iterator: Iterating {}
                """
            #expect(`Lint.Rule Tests`.`extension file naming Tests`.findings(in: source, file: "Sources/X/Iterator.swift").isEmpty)
            #expect(`Lint.Rule Tests`.`extension file naming Tests`.findings(in: source, file: "Sources/X/Iterator+Iterating.swift").isEmpty)
            #expect(`Lint.Rule Tests`.`extension file naming Tests`.findings(in: source, file: "Sources/X/Iterator+Iteration.swift").count == 1)
        }

        @Test
        func `a misnamed file that declares one type is left to file name nested path`() {
            let source = """
                struct Iterator {}
                extension Iterator: Sendable {}
                """
            #expect(`Lint.Rule Tests`.`extension file naming Tests`.findings(in: source, file: "Sources/X/Wrong.swift").isEmpty)
            let parsed = Lint.Source.parsed(from: source, file: "Sources/X/Wrong.swift")
            #expect(Lint.Rule.`file name nested path`.observe(parsed, .warning).findings.count == 1)
        }

        @Test
        func `a type nested via a top-level extension shell names the file by its path`() {
            let source = """
                extension Outer {
                    struct Inner {}
                }
                extension Outer.Inner: Sendable {}
                """
            #expect(`Lint.Rule Tests`.`extension file naming Tests`.findings(in: source, file: "Sources/X/Outer.Inner.swift").isEmpty)
            #expect(`Lint.Rule Tests`.`extension file naming Tests`.findings(in: source, file: "Sources/X/Outer.Inner+Sendable.swift").isEmpty)
            #expect(`Lint.Rule Tests`.`extension file naming Tests`.findings(in: source, file: "Sources/X/Outer.Inner+Topic.swift").count == 1)
        }
    }

    extension `Lint.Rule Tests`.`extension file naming Tests`.`Edge Case` {
        @Test
        func `non-spec-mirroring name still fires wherever the rule is active`() {
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: "extension Iterator: Iterating {}",
                file: "Sources/X/Iterator+NotTheRightConformance.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `non-Swift qualification of a stdlib-named protocol is not a stdlib conformance`() {
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: "extension Iterator: Rule.Sendable {}",
                file: "Sources/X/Iterator+Sendable.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `Tests path scope-excluded`() {
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: "extension Iterator: Sendable {}",
                file: "Tests/X Tests/Wrong.swift"
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`extension file naming Tests`.`Edge Case` {
        @Test
        // swiftlint:disable:next function_name_whitespace
        func
            `self-firing control - a synthetic mismatch of this rule's own extension shape fires and its corrected name does not`()
        {
            let source = "extension Rule: Iterating {}"

            let mismatched = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/X/Wrong.swift"
            )
            #expect(mismatched.count == 1)

            let corrected = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: source,
                file: "Sources/X/Rule+Iterating.swift"
            )
            #expect(corrected.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`extension file naming Tests`.Unit {
        @Test
        func `a hoisted base is filed under its public path, held only to the shape`() {
            let conformance = "extension __HashIndexed: Buffer.`Protocol` where Dense: ~Copyable {}"
            #expect(
                `Lint.Rule Tests`.`extension file naming Tests`.findings(
                    in: conformance,
                    file: "Sources/X/Hash.Indexed+Buffer.Protocol.swift"
                ).isEmpty
            )
            #expect(
                `Lint.Rule Tests`.`extension file naming Tests`.findings(
                    in: conformance,
                    file: "Sources/X/Hash.Indexed+Topic.swift"
                ).count == 1
            )
            #expect(
                `Lint.Rule Tests`.`extension file naming Tests`.findings(
                    in: "extension __BufferShared where B == Hash.Indexed { func go() {} }",
                    file: "Sources/X/Buffer.Shared where B is Hash.Indexed.swift"
                ).isEmpty
            )
        }

        @Test
        func `the repair leaves a hoisted base's file where it is`() {
            let parsed = Lint.Source.parsed(
                from: "extension __HashIndexed: Buffer.`Protocol` where Dense: ~Copyable {}",
                file: "Sources/X/Hash.Indexed+Buffer.Protocol.swift"
            )
            #expect(Lint.Rule.`extension file naming`.repair(parsed) == .unchanged)
        }
    }

    extension `Lint.Rule Tests`.`extension file naming Tests`.Unit {
        @Test
        func `a file is right under the name of a type it extends`() {
            #expect(
                `Lint.Rule Tests`.`extension file naming Tests`.findings(
                    in: "extension Iterator: Iterating {}",
                    file: "Sources/X/Iterator.swift"
                ).isEmpty
            )
            #expect(
                `Lint.Rule Tests`.`extension file naming Tests`.findings(
                    in: "extension Lint.Rule { func probe() {} }",
                    file: "Sources/X/Lint.Rule.swift"
                ).isEmpty
            )
        }

        @Test
        func `a dotted name that the file does not declare or extend is a finding`() {
            let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
                in: "extension Lint.Rule { static let `concurrency example` = 1 }",
                file: "Sources/X/Lint.Rule.Concurrency.Example.swift"
            )
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].message.contains("'Lint.Rule.concurrency example.swift'"))
            }
        }

        @Test
        func `a static member names the file`() {
            let source = "extension Lint.Rule { static let `concurrency example` = 1 }"
            #expect(
                `Lint.Rule Tests`.`extension file naming Tests`.findings(
                    in: source,
                    file: "Sources/X/Lint.Rule.concurrency example.swift"
                ).isEmpty
            )
            #expect(
                `Lint.Rule Tests`.`extension file naming Tests`.findings(
                    in: source,
                    file: "Sources/X/Lint.Rule.other example.swift"
                ).count == 1
            )
        }

        @Test
        func `of several static members the file is named for the first`() {
            let source = """
                extension Lint.Rule {
                    static let `first rule` = 1
                    static func second() -> Int { 2 }
                }
                """
            #expect(
                `Lint.Rule Tests`.`extension file naming Tests`.findings(
                    in: source,
                    file: "Sources/X/Lint.Rule.first rule.swift"
                ).isEmpty
            )
            #expect(
                `Lint.Rule Tests`.`extension file naming Tests`.findings(
                    in: source,
                    file: "Sources/X/Lint.Rule.second.swift"
                ).count == 1
            )
        }

        @Test
        func `the repair names a file of static members for its first`() {
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                "extension Lint.Rule {\n    static let `first rule` = 1\n    static let `second rule` = 2\n}\n",
                file: "Sources/X/Lint.Rule.Concurrency.First.swift"
            )
            #expect(
                proposal
                    == .edits([
                        .move(
                            from: "Sources/X/Lint.Rule.Concurrency.First.swift",
                            to: "Sources/X/Lint.Rule.first rule.swift"
                        )
                    ])
            )
        }

        @Test
        func `the repair never renames two files to one name`() {
            let first = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                "extension Lint.Rule {\n    static let `alpha` = 1\n}\n",
                file: "Sources/X/Lint.Rule.Concurrency.Alpha.swift",
                files: ["Sources/X/Lint.Rule.swift": "extension Lint {\n    struct Rule {}\n}\n"]
            )
            let second = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                "extension Lint.Rule {\n    static let `beta` = 1\n}\n",
                file: "Sources/X/Lint.Rule.Concurrency.Beta.swift",
                files: ["Sources/X/Lint.Rule.swift": "extension Lint {\n    struct Rule {}\n}\n"]
            )
            #expect(
                first == .edits([.move(from: "Sources/X/Lint.Rule.Concurrency.Alpha.swift", to: "Sources/X/Lint.Rule.alpha.swift")])
            )
            #expect(
                second == .edits([.move(from: "Sources/X/Lint.Rule.Concurrency.Beta.swift", to: "Sources/X/Lint.Rule.beta.swift")])
            )
            let taken = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                "extension Lint.Rule {\n    static let `alpha` = 1\n}\n",
                file: "Sources/X/Lint.Rule.Concurrency.Alpha.swift",
                files: ["Sources/X/Lint.Rule.alpha.swift": "extension Lint.Rule {\n    static let `alpha` = 1\n}\n"]
            )
            #expect(taken == .unchanged)
        }

        @Test
        func `the repair names a file that declares its own type for that type`() {
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                "struct Iterator {}\n\nextension Iterator: Iterating {}\n",
                file: "Sources/X/Iterator+Iteration.swift"
            )
            #expect(proposal == .edits([.move(from: "Sources/X/Iterator+Iteration.swift", to: "Sources/X/Iterator.swift")]))
        }
    }

    extension `Lint.Rule Tests`.`extension file naming Tests`.`Edge Case` {
        @Test
        func `a helper visitor class does not name a file of static members`() {
            let source = """
                extension Lint.Rule {
                    static let `lock value escape` = 1
                }
                final class LockCollector: SyntaxVisitor {}
                """
            #expect(
                `Lint.Rule Tests`.`extension file naming Tests`.findings(
                    in: source,
                    file: "Sources/X/Lint.Rule.lock value escape.swift"
                ).isEmpty
            )
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                source,
                file: "Sources/X/Lint.Rule.Concurrency.LockValueEscape.swift"
            )
            #expect(
                proposal
                    == .edits([
                        .move(
                            from: "Sources/X/Lint.Rule.Concurrency.LockValueEscape.swift",
                            to: "Sources/X/Lint.Rule.lock value escape.swift"
                        )
                    ])
            )
        }
    }
#endif
