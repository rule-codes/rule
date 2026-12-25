#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Linter_Rule_Rules
    import Rule
    import Rule_Linter_Rule_Manifest
    import Rule_Linter_Rule_Naming
    import Rule_Linter_Rule_Raw_Value
    import Rule_Linter_Rule_Structure
    import Rule_Linter_Rule_Testing
    import Testing

    extension Lint.Rule.Bundle.Test {
        @Suite
        struct `standard Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension Lint.Rule.Bundle.Test.`standard Tests` {
        static let standard = Lint.Rule.Bundle.rule.located(
            in: Rule.Repository.Coordinate(name: "iso-9945", kind: .standard),
            standing: Rule.Repository.Standing(kind: "standard")
        )

        static let composition = Lint.Rule.Bundle.rule.located(
            in: Rule.Repository.Coordinate(name: "json", kind: .composition),
            standing: Rule.Repository.Standing(kind: "composition")
        )

        static func applies(_ id: Lint.Rule.ID, in bundle: [Lint.Rule.Configuration]) -> Swift::Bool? {
            bundle.first { $0.rule.id == id }?.rule.controls.contains { $0.applicability.isApplicable }
        }

        @Test func `a standard lints under the rules of every other library`() {
            #expect(Self.standard.map(\.rule.id) == Lint.Rule.Bundle.rule.map(\.rule.id))
            #expect(Self.composition.map(\.rule.id) == Lint.Rule.Bundle.rule.map(\.rule.id))
        }

        @Test func `the compound naming and file naming rules do not apply to a standard`() {
            for id in Lint.Rule.Bundle.compound {
                #expect(Self.applies(id, in: Self.standard) == false, "\(id)")
                #expect(Self.applies(id, in: Self.composition) == true, "\(id)")
            }
            let source = "struct HTTPRequestHeader {}"
            #expect(Self.findings(Lint.Rule.`compound type name`.id, source) == 0)
            #expect(Self.findings(Lint.Rule.`compound type name`.id, source, in: Self.composition) == 1)
        }

        @Test func `standard name applies to a standard only`() {
            #expect(Self.applies(Lint.Rule.`standard name`.id, in: Self.standard) == true)
            #expect(Self.applies(Lint.Rule.`standard name`.id, in: Self.composition) == false)
            let source = "let package = Package(name: \"swift-rfc-3986\", targets: [.target(name: \"RFC 3986\")])"
            #expect(Self.manifestFindings(Lint.Rule.`standard name`.id, source) == 1)
            #expect(Self.manifestFindings(Lint.Rule.`standard name`.id, source, in: Self.composition) == 0)
        }

        @Test func `path name grammar checks directories only`() {
            let rule = Self.standard.first { $0.rule.id == Lint.Rule.`path name grammar`.id }?.rule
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

    extension Lint.Rule.Bundle.Test.`standard Tests` {
        static func rule(
            _ id: Lint.Rule.ID,
            in bundle: [Lint.Rule.Configuration] = Lint.Rule.Bundle.Test.`standard Tests`.standard
        )
            -> Lint.Rule?
        {
            bundle.first { $0.rule.id == id }?.rule
        }

        static func findings(
            _ id: Lint.Rule.ID,
            _ source: Swift::String,
            in bundle: [Lint.Rule.Configuration] = Lint.Rule.Bundle.Test.`standard Tests`.standard
        ) -> Swift::Int? {
            let file = Lint.Source.parsed(from: source, file: "Sources/ISO 9945 Kernel/ISO.9945.Kernel.swift")
            return rule(id, in: bundle)?.observe(file, .warning).findings.count
        }

        @Test func `a naming rule spares a declaration that mirrors a C declaration`() {
            let source = "public struct stat { var raw: Glibc.stat }"
            #expect(Self.findings(Lint.Rule.`type name capital`.id, source) == 0)
            #expect(Self.findings(Lint.Rule.`type name capital`.id, source, in: Lint.Rule.Bundle.Test.`standard Tests`.composition) == 1)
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
            #expect(Lint.Rule.Bundle.spelling.isSubset(of: Set(Self.standard.map(\.rule.id))))
        }

        @Test func `a nested type mirrors its C original`() {
            let alias = "enum Socket { public struct SocketType { var raw: WinSDK.SocketType } }"
            #expect(Self.findings(Lint.Rule.`redundant prefix`.id, alias, in: Lint.Rule.Bundle.Test.`standard Tests`.composition) == 1)
            #expect(Self.findings(Lint.Rule.`redundant prefix`.id, alias) == 0)
        }
    }

    extension Lint.Rule.Bundle.Test.`standard Tests` {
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
            #expect(Self.findings(Lint.Rule.`raw value access`.id, source, in: Lint.Rule.Bundle.Test.`standard Tests`.composition) == 5)
        }

        @Test func `a raw pointer bound on its way to a C function is spared`() {
            let source = """
                func symbol(_ handle: Handle, _ name: UnsafePointer<CChar>) -> FARPROC? {
                    WinSDK.GetProcAddress(handle.rawValue.assumingMemoryBound(to: HINSTANCE__.self), name)
                }
                """
            #expect(Self.findings(Lint.Rule.`chained rawvalue access`.id, source) == 0)
            #expect(Self.findings(Lint.Rule.`raw value access`.id, source) == 0)
            #expect(Self.findings(Lint.Rule.`chained rawvalue access`.id, source, in: Lint.Rule.Bundle.Test.`standard Tests`.composition) == 1)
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
            #expect(Self.findings(Lint.Rule.`int public parameter`.id, passed, in: Lint.Rule.Bundle.Test.`standard Tests`.composition) == 1)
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
            #expect(Lint.Rule.Bundle.boundary.isSubset(of: Set(Self.standard.map(\.rule.id))))
            #expect(Lint.Rule.Bundle.boundary.isDisjoint(with: Lint.Rule.Bundle.spelling))
        }
    }

    extension Lint.Rule.Bundle.Test.`standard Tests` {
        static func manifestFindings(
            _ id: Lint.Rule.ID,
            _ source: Swift::String,
            in bundle: [Lint.Rule.Configuration] = Lint.Rule.Bundle.Test.`standard Tests`.standard
        ) -> Swift::Int? {
            let file = Lint.Source.parsed(from: source, file: "Package.swift")
            return rule(id, in: bundle)?.observe(file, .warning).findings.count
        }

        @Test func `a repository named for its standards body alone is no plural`() {
            let source = "let package = Package(name: \"incits\")"
            #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, source) == 0)
            #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, source, in: Lint.Rule.Bundle.Test.`standard Tests`.composition) == 1)
            let document = "let package = Package(name: \"incits-tables\")"
            #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, document) == 1)
        }

        @Test func `a namespace is named for its body, with or without publications, and its target for the body alone`() {
            for (name, target, count) in [("iso", "ISO", 0), ("iso-publications", "ISO", 0), ("iso-publications", "ISO Publications", 1)] {
                let source = "let package = Package(name: \"\(name)\", targets: [.target(name: \"\(target)\")])"
                #expect(Self.manifestFindings(Lint.Rule.`standard name`.id, source) == count, "\(name) \(target)")
                #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, source) == 0)
                #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, source, in: Lint.Rule.Bundle.Test.`standard Tests`.composition) == 0)
            }
        }

        @Test func `a standard whose own name is plural keeps that name`() {
            let source =
                "let package = Package(name: \"iana-media-types\", targets: [.target(name: \"IANA Media Types\")])"
            #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, source) == 0)
            #expect(Self.manifestFindings(Lint.Rule.`standard name`.id, source) == 0)
            #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, source, in: Lint.Rule.Bundle.Test.`standard Tests`.composition) == 1)
            let domain =
                "let package = Package(name: \"agentskills-io-agent-skills\", targets: [.target(name: \"Agent Skills\")])"
            #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, domain) == 0)
            let other = "let package = Package(name: \"iana-media-types\", targets: [.target(name: \"Media Types\")])"
            #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, other) == 1)
        }

        @Test func `a standard's primary target keeps the hyphen of its document number`() {
            let part = "let package = Package(name: \"iso-9613-1\", targets: [.target(name: \"ISO 9613-1\")])"
            #expect(Self.manifestFindings(Lint.Rule.`standard name`.id, part) == 0)
            let spaced = "let package = Package(name: \"iso-9613-1\", targets: [.target(name: \"ISO 9613 1\")])"
            #expect(Self.manifestFindings(Lint.Rule.`standard name`.id, spaced) == 0)
            let bodiless = "let package = Package(name: \"iso-9613-1\", targets: [.target(name: \"9613-1\")])"
            #expect(Self.manifestFindings(Lint.Rule.`standard name`.id, bodiless) == 1)
        }

        @Test(arguments: [
            ("nist-fips-180-4", "NIST FIPS 180-4", "nist nist-fips", 1), ("nist-fips-180", "NIST FIPS 180", "nist nist-fips", 0),
            ("incits-4-1986", "INCITS 4-1986", "incits", 1), ("incits-4", "INCITS 4", "incits", 0),
            ("iso-9613-1", "ISO 9613-1", "iso", 1), ("iso-9613-1", "ISO 9613-1", "iso iso-9613", 0),
            ("iec-61966-2-1", "IEC 61966-2-1", "iec iec-61966", 1),
            ("iec-61966-2-1", "IEC 61966-2-1", "iec iec-61966 iec-61966-2", 0),
            ("nist-sp-800-38d", "NIST SP 800-38D", "nist nist-sp nist-sp-800", 0),
            ("nist-sp-800-63b-4", "NIST SP 800-63B-4", "nist nist-sp nist-sp-800", 1),
        ])
        func `a number after another number needs a repository of the fleet above it`(
            repository: Swift::String,
            target: Swift::String,
            namespaces: Swift::String,
            count: Swift::Int
        ) {
            let bundle = Lint.Rule.Bundle.rule.located(
                in: Rule.Repository.Coordinate(name: repository, kind: .standard),
                standing: Rule.Repository.Standing(
                    kind: "standard",
                    namespaces: Swift::Set(namespaces.split(separator: " ").map { Swift::String($0) })
                )
            )
            let source = "let package = Package(name: \"\(repository)\", targets: [.target(name: \"\(target)\")])"
            #expect(Self.manifestFindings(Lint.Rule.`standard name`.id, source, in: bundle) == count)
        }

        @Test func `a standard keeps its standard's value names`() {
            let source =
                "extension W3C.CSS { public enum TextTransform { case uppercase, lowercase }\n"
                + "public enum TextWrap { case pretty }\npublic enum MathShift { case compact } }"
            #expect(Self.findings(Lint.Rule.`fleet word`.id, source) == 0)
            #expect(Self.findings(Lint.Rule.`fleet word`.id, source, in: Lint.Rule.Bundle.Test.`standard Tests`.composition) == 4)
            let member = "extension W3C.CSS { public func render(prettyPrinted: Bool) {} }"
            #expect(Self.findings(Lint.Rule.`fleet word`.id, member) == 1)
        }

        @Test func `a repository named for an operating system is no plural`() {
            let source = "let package = Package(name: \"windows\")"
            #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, source) == 0)
            #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, source, in: Lint.Rule.Bundle.Test.`standard Tests`.composition) == 0)
        }

        @Test func `a repository named by an abbreviation that ends in s is no plural`() {
            for name in ["tls", "dtls", "dns"] {
                let source = "let package = Package(name: \"\(name)\")"
                #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, source) == 0)
                #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, source, in: Lint.Rule.Bundle.Test.`standard Tests`.composition) == 0)
            }
        }

        @Test func `a product keeps a plural name and still names no language`() {
            let product = Lint.Rule.Bundle.rule.located(in: nil, standing: Rule.Repository.Standing(kind: "product"))
            let id = Lint.Rule.`repository name`.id
            #expect(Self.manifestFindings(id, "let package = Package(name: \"tours\")", in: product) == 0)
            #expect(Self.manifestFindings(id, "let package = Package(name: \"swift-tours\")", in: product) == 1)
        }

        @Test func `an interface keeps the plural name its publisher gives the product`() {
            let bundle = Lint.Rule.Bundle.rule.located(in: nil, standing: Rule.Repository.Standing(kind: "composition"))
            let id = Lint.Rule.`repository name`.id
            #expect(Self.manifestFindings(id, "let package = Package(name: \"meta-threads\")", in: bundle) == 0)
            #expect(Self.manifestFindings(id, "let package = Package(name: \"meta-posts\")", in: bundle) == 1)
        }

        @Test(arguments: ["tours", "threads", "sockets", "worker-threads"])
        func `a plural name of any other repository is found`(name: Swift::String) {
            let source = "let package = Package(name: \"\(name)\")"
            let composition = Lint.Rule.Bundle.Test.`standard Tests`.composition
            #expect(Self.manifestFindings(Lint.Rule.`repository name`.id, source, in: composition) == 1)
        }

        @Test func `a standards body named by its domain is spelled without the domain ending`() {
            let primary = "let package = Package(name: \"dwarfstd-org-dwarf\", targets: [.target(name: \"Dwarfstd Dwarf\")])"
            #expect(Self.manifestFindings(Lint.Rule.`standard name`.id, primary) == 0)
            let ending =
                "let package = Package(name: \"dwarfstd-org-dwarf\", targets: [.target(name: \"Dwarfstd Org Dwarf\")])"
            #expect(Self.manifestFindings(Lint.Rule.`standard name`.id, ending) == 1)
        }
    }
#endif
