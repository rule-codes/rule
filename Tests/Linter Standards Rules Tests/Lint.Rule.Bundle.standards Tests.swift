import Lint
import Linter_Rule_Rules
import Linter_Rule_Test_Support
import Linter_Standards_Rules
import Rule_Linter_Rule_Manifest
import Rule_Linter_Rule_Naming
import Rule_Linter_Rule_Raw_Value
import Rule_Linter_Rule_Structure
import Rule_Linter_Rule_Testing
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

    @Test func `count is rule minus four plus standard name`() {
        #expect(Lint.Rule.Bundle.standards.count == Lint.Rule.Bundle.rule.count - 4 + 1)
    }

    @Test func `excluded rules are absent`() {
        let standardsIDs = Set(Lint.Rule.Bundle.standards.map(\.rule.id))
        #expect(!standardsIDs.contains(Lint.Rule.`compound identifier`.id))
        #expect(!standardsIDs.contains(Lint.Rule.`compound type name`.id))
        #expect(!standardsIDs.contains(Lint.Rule.`file name nested path`.id))
        #expect(!standardsIDs.contains(Lint.Rule.`extension file naming`.id))
    }

    @Test func `test file suffix is retained`() {
        let standardsIDs = Set(Lint.Rule.Bundle.standards.map(\.rule.id))
        #expect(standardsIDs.contains(Lint.Rule.`test file suffix`.id))
    }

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
    static func rule(
        _ id: Lint.Rule.ID,
        in bundle: [Lint.Rule.Configuration] = Lint.Rule.Bundle.standards
    )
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

    @Test func `a naming rule spares a declaration that mirrors a C declaration`() {
        let source = "public struct stat { var raw: Glibc.stat }"
        #expect(Self.findings(Lint.Rule.`type name capital`.id, source) == 0)
        #expect(Self.findings(Lint.Rule.`type name capital`.id, source, in: Lint.Rule.Bundle.rule) == 1)
    }

    @Test func `a naming rule judges a declaration that names no C declaration`() {
        #expect(Self.findings(Lint.Rule.`type name capital`.id, "public struct stat { var raw: Int32 }") == 1)
        #expect(Self.findings(Lint.Rule.`type name capital`.id, "public struct stat { var raw: Kernel.stat }") == 1)
        #expect(Self.findings(Lint.Rule.`type name capital`.id, "public struct stat { var raw: Glibc.statfs }") == 1)
    }

    @Test func `a declaration nested in a mirror is judged by itself`() {
        let source = "public struct stat { var raw: Glibc.stat\n struct mode {} }"
        #expect(Self.findings(Lint.Rule.`type name capital`.id, source) == 1)
    }

    @Test func `other rules still apply to a mirror`() {
        let source = "extension Kernel { public static func getpid(_ x: Int) -> Int32 { Glibc.getpid() } }"
        #expect(Self.findings(Lint.Rule.`int public parameter`.id, source) == 1)
        #expect(!Lint.Rule.Bundle.spelling.contains(Lint.Rule.`int public parameter`.id))
        #expect(!Lint.Rule.Bundle.spelling.contains(Lint.Rule.`bool public parameter`.id))
    }

    @Test func `the spared rules are rules of the bundle`() {
        let standardsIDs = Set(Lint.Rule.Bundle.standards.map(\.rule.id))
        #expect(Lint.Rule.Bundle.spelling.isSubset(of: standardsIDs))
    }

    @Test func `a nested type mirrors its C original`() {
        let alias = "enum Socket { public struct SocketType { var raw: WinSDK.SocketType } }"
        #expect(Self.findings(Lint.Rule.`redundant prefix`.id, alias, in: Lint.Rule.Bundle.rule) == 1)
        #expect(Self.findings(Lint.Rule.`redundant prefix`.id, alias) == 0)
    }
}

extension `Lint.Rule.Bundle Tests`.`standards Tests` {
    @Test func `a raw value handed to a C function is spared`() {
        let source = """
            extension Kernel {
                func listen(_ socket: Socket, _ backlog: Backlog) {
                    _ = WinSDK.listen(SOCKET(socket), backlog.rawValue)
                    _ = unsafe WinSDK.VirtualAlloc(nil, SIZE_T(length.underlying.rawValue), type, protection)
                    _ = Glibc.kill(process.rawValue, Int32(bitPattern: signal.rawValue))
                    _ = unsafe Darwin.mkdir(path, mode_t(permissions.rawValue))
                }
            }
            """
        #expect(Self.findings(Lint.Rule.`raw value access`.id, source) == 0)
        #expect(Self.findings(Lint.Rule.`raw value access`.id, source, in: Lint.Rule.Bundle.rule) == 5)
    }

    @Test func `a raw pointer bound on its way to a C function is spared`() {
        let source = """
            func symbol(_ handle: Handle, _ name: UnsafePointer<CChar>) -> FARPROC? {
                WinSDK.GetProcAddress(handle.rawValue.assumingMemoryBound(to: HINSTANCE__.self), name)
            }
            """
        #expect(Self.findings(Lint.Rule.`chained rawvalue access`.id, source) == 0)
        #expect(Self.findings(Lint.Rule.`raw value access`.id, source) == 0)
        #expect(Self.findings(Lint.Rule.`chained rawvalue access`.id, source, in: Lint.Rule.Bundle.rule) == 1)
    }

    @Test func `a raw value not handed straight to a C function is judged`() {
        let unqualified = "func f(_ s: Socket) { _ = listen(s.rawValue, 0) }"
        #expect(Self.findings(Lint.Rule.`raw value access`.id, unqualified) == 1)
        let own = "func f(_ s: Socket) { _ = Kernel.listen(s.rawValue, 0) }"
        #expect(Self.findings(Lint.Rule.`raw value access`.id, own) == 1)
        let arithmetic = "func f(_ l: Length) { _ = WinSDK.MapViewOfFile(h, a, DWORD(o + Int64(l.rawValue)), 0) }"
        #expect(Self.findings(Lint.Rule.`raw value access`.id, arithmetic) == 1)
        let comparison = "func f(_ l: Length) { _ = Darwin.msync(p, n, l.rawValue > 0 ? 1 : 0) }"
        #expect(Self.findings(Lint.Rule.`raw value access`.id, comparison) == 1)
        let chain = "func f(_ n: Name) { _ = Glibc.puts(n.rawValue.lowercased()) }"
        #expect(Self.findings(Lint.Rule.`chained rawvalue access`.id, chain) == 1)
    }

    @Test func `an Int parameter handed to a C function is spared`() {
        let passed =
            "extension Kernel { public static func close(_ descriptor: Int) { _ = Glibc.close(Int32(descriptor)) } }"
        #expect(Self.findings(Lint.Rule.`int public parameter`.id, passed) == 0)
        #expect(Self.findings(Lint.Rule.`int public parameter`.id, passed, in: Lint.Rule.Bundle.rule) == 1)
        let kept =
            "extension Kernel { public static func close(_ descriptor: Int, _ count: Int) "
            + "{ _ = Glibc.close(Int32(descriptor)) } }"
        #expect(Self.findings(Lint.Rule.`int public parameter`.id, kept) == 1)
        let result =
            "extension Kernel { public static func close(_ descriptor: Int) -> Int "
            + "{ Int(Glibc.close(Int32(descriptor))) } }"
        #expect(Self.findings(Lint.Rule.`int public parameter`.id, result) == 1)
    }

    @Test func `the boundary rules are rules of the bundle`() {
        let standardsIDs = Set(Lint.Rule.Bundle.standards.map(\.rule.id))
        #expect(Lint.Rule.Bundle.boundary.isSubset(of: standardsIDs))
        #expect(Lint.Rule.Bundle.boundary.isDisjoint(with: Lint.Rule.Bundle.spelling))
    }
}

extension `Lint.Rule.Bundle Tests`.`standards Tests` {
    static func manifestFindings(
        _ id: Lint.Rule.ID,
        _ source: Swift::String,
        in bundle: [Lint.Rule.Configuration] = Lint.Rule.Bundle.standards
    ) -> Swift::Int? {
        let file = Lint.Source.parsed(from: source, file: "Package.swift")
        return rule(id, in: bundle)?.observe(file, .warning).findings.count
    }

    @Test func `a repository named for its standards body alone is no plural`() {
        let source = "let package = Package(name: \"incits\")"
        #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, source) == 0)
        #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, source, in: Lint.Rule.Bundle.rule) == 1)
        let document = "let package = Package(name: \"incits-tables\")"
        #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, document) == 1)
    }

    @Test func `a standards body named by its domain is spelled without the domain ending`() {
        let primary = "let package = Package(name: \"dwarfstd-org-dwarf\", targets: [.target(name: \"Dwarfstd Dwarf\")])"
        #expect(Self.manifestFindings(Lint.Rule.`standard name`.id, primary) == 0)
        let ending =
            "let package = Package(name: \"dwarfstd-org-dwarf\", targets: [.target(name: \"Dwarfstd Org Dwarf\")])"
        #expect(Self.manifestFindings(Lint.Rule.`standard name`.id, ending) == 1)
    }
}
