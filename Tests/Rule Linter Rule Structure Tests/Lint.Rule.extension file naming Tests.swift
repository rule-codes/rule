import Lint
import Linter_Rule_Test_Support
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
        let parsed = Lint.Source.parsed(from: source, file: file)
        return Lint.Rule.`extension file naming`.observe(parsed, .warning).findings
    }
}

extension `Lint.Rule Tests`.`extension file naming Tests`.Unit {
    @Test
    func `conformance-adding extension with wrong or missing plus segment fires`() {
        let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
            in: "extension Iterator: Iterating {}",
            file: "Sources/X/Iterator.swift"
        )
        #expect(findings.count == 1)
        if findings.count == 1 {
            #expect(findings[0].identifier == "extension file naming")
            #expect(findings[0].message.contains("Iterator+Iterating.swift"))
        }
    }

    @Test
    func `stdlib-only conformance extension file fires relocation regardless of basename`() {
        let source = "extension Iterator: Sendable {}"
        let canonicalLooking = `Lint.Rule Tests`.`extension file naming Tests`.findings(
            in: source,
            file: "Sources/X/Iterator+Sendable.swift"
        )
        #expect(canonicalLooking.count == 1)
        if canonicalLooking.count == 1 {
            #expect(canonicalLooking[0].message.contains("standard-library conformances"))
            #expect(canonicalLooking[0].message.contains("'Iterator.swift'"))
        }

        let bare = `Lint.Rule Tests`.`extension file naming Tests`.findings(
            in: source,
            file: "Sources/X/Iterator.swift"
        )
        #expect(bare.count == 1)
    }

    @Test
    func `module-qualified stdlib conformance is still stdlib`() {
        let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
            in: "extension Iterator: Swift.Hashable { func hash(into hasher: inout Hasher) {} }",
            file: "Sources/X/Iterator+Hashable.swift"
        )
        #expect(findings.count == 1)
        if findings.count == 1 {
            #expect(findings[0].message.contains("standard-library conformances"))
        }
    }

    @Test
    func `several stdlib-only conformance extensions in one file fire once`() {
        let source = """
            extension Iterator: Sendable {}
            extension Iterator: Equatable {}
            """
        let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
            in: source,
            file: "Sources/X/Iterator+Sendable.swift"
        )
        #expect(findings.count == 1)
    }

    @Test
    func `stdlib conformance alongside a non-stdlib one does not name the file`() {
        let source = "extension Iterator: Sendable, Iterating {}"
        let namedForStdlib = `Lint.Rule Tests`.`extension file naming Tests`.findings(
            in: source,
            file: "Sources/X/Iterator+Sendable.swift"
        )
        #expect(namedForStdlib.count == 1)
        if namedForStdlib.count == 1 {
            #expect(namedForStdlib[0].message.contains("Iterator+Iterating.swift"))
        }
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

    @Test
    func `conversion initializer may be owned by its input domain`() {
        let source = """
            extension Algebra.Magma {
                init(_ group: Algebra.Group<Element>) {}
            }
            """
        let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
            in: source,
            file: "Sources/Algebra Group/Algebra.Group+Algebra.Magma.swift"
        )
        #expect(findings.isEmpty)
    }

    @Test
    func `nested conversion owner path is preserved`() {
        let source = """
            extension Algebra.Monoid.Commutative {
                init(_ group: Algebra.Group<Element>.Abelian) {}
            }
            """
        let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
            in: source,
            file: "Sources/Algebra Group/Algebra.Group.Abelian+Algebra.Monoid.Commutative.swift"
        )
        #expect(findings.isEmpty)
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
    func `file with a primary nominal type is 006's surface, not fired here`() {
        let source = """
            struct Iterator {}
            extension Iterator: Sendable {}
            """
        let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
            in: source,
            file: "Sources/X/Wrong.swift"
        )
        #expect(findings.isEmpty)
    }

    @Test
    func `type nested via a top-level extension shell is still 006's surface`() {
        let source = """
            extension Outer {
                struct Inner {}
            }
            extension Outer.Inner: Sendable {}
            """
        let findings = `Lint.Rule Tests`.`extension file naming Tests`.findings(
            in: source,
            file: "Sources/X/Wrong.swift"
        )
        #expect(findings.isEmpty)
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
