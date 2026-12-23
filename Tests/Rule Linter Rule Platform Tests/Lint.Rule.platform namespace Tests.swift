#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule
    import Testing

    @testable import Rule_Linter_Rule_Platform

    extension `Lint.Rule Tests` {
        @Suite
        struct `platform namespace Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`platform namespace Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "Sources/Process/Process.Spawn.swift",
            platform: Swift::Bool = false
        ) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`platform namespace`(in: Rule.Repository.Standing(platform: platform)).observe(parsed, .error).findings
        }
    }

    extension `Lint.Rule Tests`.`platform namespace Tests`.Unit {
        @Test
        func `a user above kernel that names POSIX.Kernel is found`() {
            let findings = `Lint.Rule Tests`.`platform namespace Tests`.findings(
                in: "let size: POSIX.Kernel.File.Size = 0"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.identifier == "platform namespace")
            #expect(findings.first?.severity == .error)
        }

        @Test
        func `each platform root is found in a call and in a type`() {
            for root in ["POSIX", "Windows", "Darwin", "Linux"] {
                let source = "func f(_ x: \(root).Kernel.Thread.ID) { \(root).Kernel.Process.Exit.now(0) }"
                #expect(`Lint.Rule Tests`.`platform namespace Tests`.findings(in: source).count == 2, "\(root)")
            }
        }

        @Test
        func `code inside #if os(Linux) above kernel is found`() {
            let source = """
                #if os(Linux)
                let affinity = Linux.Kernel.Thread.Affinity.self
                #elseif os(Windows)
                let exit = Windows.Kernel.Process.Exit.self
                #endif
                """
            #expect(`Lint.Rule Tests`.`platform namespace Tests`.findings(in: source).count == 2)
        }

        @Test
        func `a platform package is clean`() {
            let findings = `Lint.Rule Tests`.`platform namespace Tests`.findings(
                in: "extension POSIX.Kernel.IO.Read {}",
                file: "Sources/POSIX Kernel/POSIX.Kernel.IO.Read.swift",
                platform: true
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a package of a platform layer is clean`() {
            let parsed = Lint.Source.parsed(
                from: "extension POSIX.Kernel.IO.Read {}",
                file: Lint.Source.Name("Sources/ISO 9945/ISO_9945.IO.swift")
            )
            let standing = Rule.Repository.Standing(kind: "standard", layer: .standard)
            #expect(Lint.Rule.`platform namespace`(in: standing).observe(parsed, .error).findings.isEmpty)
        }

        @Test
        func `the holder of the role kernel is clean`() {
            let findings = `Lint.Rule Tests`.`platform namespace Tests`.findings(
                in: "#if os(Linux)\npublic typealias Thread = Linux.Kernel.Thread\n#endif",
                file: "Sources/Kernel Thread/Kernel.Thread.swift",
                platform: true
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a module-qualified Kernel is clean`() {
            #expect(`Lint.Rule Tests`.`platform namespace Tests`.findings(in: "let size: Kernel::Kernel.File.Size = 0").isEmpty)
            #expect(`Lint.Rule Tests`.`platform namespace Tests`.findings(in: "let size = Kernel.File.Size(0)").isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`platform namespace Tests`.`Edge Case` {
        @Test
        func `a module-qualified platform root is found`() {
            #expect(`Lint.Rule Tests`.`platform namespace Tests`.findings(in: "let size: POSIX_Kernel::POSIX.Kernel.File.Size = 0").count == 1)
        }

        @Test
        func `a platform root without Kernel, and Kernel under another root, are clean`() {
            let source = "let a = Darwin.Mach.self\nlet b = Process.Kernel.self\nlet c: Linux.Topology? = nil"
            #expect(`Lint.Rule Tests`.`platform namespace Tests`.findings(in: source).isEmpty)
        }

        @Test
        func `the manifest is not read`() {
            #expect(`Lint.Rule Tests`.`platform namespace Tests`.findings(in: "let a = POSIX.Kernel.self", file: "Package.swift").isEmpty)
        }
    }
#endif
