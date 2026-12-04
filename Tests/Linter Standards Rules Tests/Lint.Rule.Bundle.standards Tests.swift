import Rule_Linter_Rule_Naming
import Rule_Linter_Rule_Structure
import Rule_Linter_Rule_Testing
import Lint
import Linter_Rule_Rules
import Linter_Rules_Test_Support
import Linter_Standards_Rules
import Testing

enum `Lint.Rule.Bundle Tests` {}

extension `Lint.Rule.Bundle Tests` {
    @Suite
    struct `standards Tests` {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
    }
}

extension `Lint.Rule.Bundle Tests`.`standards Tests` {
    /// The standards bundle removes EXACTLY the two compound-naming rules
    /// and the two file-naming rules from the rule bundle — no more,
    /// no fewer.
    @Test func `subtracts exactly the compound naming and file naming rules`() {
        let ruleIDs = Set(Lint.Rule.Bundle.rule.map(\.rule.id))
        let standardsIDs = Set(Lint.Rule.Bundle.standards.map(\.rule.id))
        let removed = ruleIDs.subtracting(standardsIDs)
        #expect(
            removed == [
                Lint.Rule.`compound identifier`.id,
                Lint.Rule.`compound type name`.id,
                Lint.Rule.`file name nested path`.id,
                Lint.Rule.`extension file naming`.id,
            ]
        )
    }

    /// The subtraction removes four entries — the count drops by exactly four.
    @Test func `count is rule minus four`() {
        #expect(Lint.Rule.Bundle.standards.count == Lint.Rule.Bundle.rule.count - 4)
    }

    /// Neither excluded rule survives in the standards bundle.
    @Test func `excluded rules are absent`() {
        let standardsIDs = Set(Lint.Rule.Bundle.standards.map(\.rule.id))
        #expect(!standardsIDs.contains(Lint.Rule.`compound identifier`.id))
        #expect(!standardsIDs.contains(Lint.Rule.`compound type name`.id))
        #expect(!standardsIDs.contains(Lint.Rule.`file name nested path`.id))
        #expect(!standardsIDs.contains(Lint.Rule.`extension file naming`.id))
    }

    /// TEST-009 stays in the standards bundle unconditionally (#6 D4).
    @Test func `test file suffix is retained`() {
        let standardsIDs = Set(Lint.Rule.Bundle.standards.map(\.rule.id))
        #expect(standardsIDs.contains(Lint.Rule.`test file suffix`.id))
    }

    /// Every other rule-tier rule is preserved unchanged.
    @Test func `all other rules of the rule bundle are retained`() {
        let excluded: Set<Lint.Rule.ID> = [
            Lint.Rule.`compound identifier`.id,
            Lint.Rule.`compound type name`.id,
            Lint.Rule.`file name nested path`.id,
            Lint.Rule.`extension file naming`.id,
        ]
        let standardsIDs = Set(Lint.Rule.Bundle.standards.map(\.rule.id))
        for configuration in Lint.Rule.Bundle.rule
        where !excluded.contains(configuration.rule.id) {
            #expect(standardsIDs.contains(configuration.rule.id))
        }
    }
}

extension `Lint.Rule.Bundle Tests`.`standards Tests` {
    /// A standard's type names are its specification's, so a file named for one is no path finding; a concatenated
    /// directory still is.
    @Test func `path name grammar checks directories only`() {
        let rule = Lint.Rule.Bundle.standards.first { $0.rule.id == Lint.Rule.`path name grammar`.id }?.rule
        let file = Lint.Source.parsed(
            from: "extension IETF.RFC.`8446`.Handshake.ClientHello { enum Error {} }",
            file: "Sources/IETF RFC 8446/IETF.RFC.8446.Handshake.ClientHello.Error.swift"
        )
        let directory = Lint.Source.parsed(
            from: "struct Command {}",
            file: "Sources/RuleArchitectureCLI/Command.swift"
        )
        #expect(rule?.observe(file, .warning).findings.isEmpty == true)
        #expect(rule?.observe(directory, .warning).findings.count == 1)
    }
}

extension `Lint.Rule.Bundle Tests`.`standards Tests` {
    static func rule(_ id: Lint.Rule.ID, in bundle: [Lint.Rule.Configuration] = Lint.Rule.Bundle.standards)
        -> Lint.Rule?
    {
        bundle.first { $0.rule.id == id }?.rule
    }

    static func findings(
        _ id: Lint.Rule.ID,
        _ source: Swift::String,
        in bundle: [Lint.Rule.Configuration] = Lint.Rule.Bundle.standards
    ) -> Swift::Int? {
        let file = Lint.Source.parsed(from: source, file: "Sources/ISO 9945 Kernel/ISO.9945.Kernel.swift")
        return rule(id, in: bundle)?.observe(file, .warning).findings.count
    }

    /// A name that mirrors a foreign C interface keeps its spelling: a naming rule gives no finding on it in a
    /// standards package, and still does in the rule bundle.
    @Test func `a naming rule spares a declaration that mirrors a C declaration`() {
        let source = "public struct stat { var raw: Glibc.stat }"
        #expect(Self.findings(Lint.Rule.`type name capital`.id, source) == 0)
        #expect(Self.findings(Lint.Rule.`type name capital`.id, source, in: Lint.Rule.Bundle.rule) == 1)
    }

    /// The reference must be qualified by a platform C module: a name the declaration does not take from C is
    /// judged as before.
    @Test func `a naming rule judges a declaration that names no C declaration`() {
        #expect(Self.findings(Lint.Rule.`type name capital`.id, "public struct stat { var raw: Int32 }") == 1)
        #expect(Self.findings(Lint.Rule.`type name capital`.id, "public struct stat { var raw: Kernel.stat }") == 1)
        #expect(Self.findings(Lint.Rule.`type name capital`.id, "public struct stat { var raw: Glibc.statfs }") == 1)
    }

    /// Only the mirroring declaration's own name is spared: a declaration nested in its body is judged by itself.
    @Test func `a declaration nested in a mirror is judged by itself`() {
        let source = "public struct stat { var raw: Glibc.stat\n struct mode {} }"
        #expect(Self.findings(Lint.Rule.`type name capital`.id, source) == 1)
    }

    /// Rules that do not judge a name still apply to a mirror.
    @Test func `other rules still apply to a mirror`() {
        let source = "extension Kernel { public static func getpid(_ x: Int) -> Int32 { Glibc.getpid() } }"
        #expect(Self.findings(Lint.Rule.`int public parameter`.id, source) == 1)
        #expect(!Lint.Rule.Bundle.spelling.contains(Lint.Rule.`int public parameter`.id))
        #expect(!Lint.Rule.Bundle.spelling.contains(Lint.Rule.`bool public parameter`.id))
    }

    /// Every rule the standards bundle spares mirrors for is a rule of the bundle.
    @Test func `the spared rules are rules of the bundle`() {
        let standardsIDs = Set(Lint.Rule.Bundle.standards.map(\.rule.id))
        #expect(Lint.Rule.Bundle.spelling.isSubset(of: standardsIDs))
    }

    /// A nested type that holds the Win32 type of its own name keeps that name, prefix and all.
    @Test func `a nested type mirrors its C original`() {
        let alias = "enum Socket { public struct SocketType { var raw: WinSDK.SocketType } }"
        #expect(Self.findings(Lint.Rule.`redundant prefix`.id, alias, in: Lint.Rule.Bundle.rule) == 1)
        #expect(Self.findings(Lint.Rule.`redundant prefix`.id, alias) == 0)
    }
}
