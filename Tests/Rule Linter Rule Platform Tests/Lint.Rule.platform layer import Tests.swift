#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Platform

    extension `Lint.Rule Tests` {
        @Suite
        struct `platform layer import Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`platform layer import Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`platform layer import`.observe(parsed, .warning).findings
        }

        static let forbiddenModules: [String] = [
            "Apple_Darwin",
            "Linux_Kernel",
            "Microsoft_Windows_32",
            "ISO_9945",
            "Darwin_Kernel",
            "Linux",
            "Windows_Kernel",
            "POSIX",
            "POSIX_Kernel",
        ]
    }

    extension `Lint.Rule Tests`.`platform layer import Tests`.Unit {
        @Test
        func `every forbidden L2-spec and L3-policy module is flagged`() {
            for module in `Lint.Rule Tests`.`platform layer import Tests`.forbiddenModules {
                let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                    in: "import \(module)",
                    file: "Sources/Consumer/Client.swift"
                )
                #expect(findings.count == 1, "expected a finding for import \(module)")
            }
        }

        @Test
        func `a bare forbidden import carries the rule identity and severity`() {
            let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                in: "import POSIX_Kernel",
                file: "Sources/Consumer/Client.swift"
            )
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "platform layer import")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `access-modified and exported import shapes are flagged`() {
            for source in [
                "public import Darwin_Kernel",
                "internal import Darwin_Kernel",
                "@_exported public import Darwin_Kernel",
                "@_exported import Darwin_Kernel",
            ] {
                let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                    in: source,
                    file: "Sources/Consumer/Client.swift"
                )
                #expect(findings.count == 1, "expected a finding for \(source)")
            }
        }

        @Test
        func `a submodule import of a forbidden module is flagged`() {
            let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                in: "import Apple_Darwin.Something",
                file: "Sources/Consumer/Client.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `a forbidden import guarded by a platform conditional is still flagged`() {
            let source = """
                #if os(macOS)
                import Darwin_Kernel
                #endif
                """
            let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                in: source,
                file: "Sources/Consumer/Client.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `repeated imports of one module collapse to one finding per file`() {
            let source = """
                import POSIX_Kernel
                #if os(Linux)
                import POSIX_Kernel
                #endif
                """
            let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                in: source,
                file: "Sources/Consumer/Client.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `distinct forbidden modules each get their own finding`() {
            let source = """
                import Darwin_Kernel
                import Linux_Kernel
                import Windows_Kernel
                """
            let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                in: source,
                file: "Sources/Consumer/Client.swift"
            )
            #expect(findings.count == 3)
        }
    }

    extension `Lint.Rule Tests`.`platform layer import Tests`.`Edge Case` {
        @Test
        func `the L3-unifier surface is NOT flagged`() {
            let source = """
                import Kernel
                import IO
                import Paths
                """
            let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                in: source,
                file: "Sources/Consumer/Client.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `raw C-library and stdlib imports are NOT flagged`() {
            let source = """
                import Darwin
                import Glibc
                import WinSDK
                import Swift
                """
            let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                in: source,
                file: "Sources/Consumer/Client.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a module merely PREFIXED by a forbidden name is NOT flagged`() {
            let source = """
                import POSIX_Kernel_Helpers
                import Apple_DarwinKit
                """
            let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                in: source,
                file: "Sources/Consumer/Client.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `empty source produces no findings`() {
            let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(in: "")
            #expect(findings.isEmpty)
        }

        @Test
        func `the default no-directory path still fires`() {
            let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(in: "import POSIX_Kernel")
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`platform layer import Tests`.Unit {

        @Test
        func `every registry package is exempt`() {
            for package in [
                "swift-kernel", "swift-cpu", "swift-darwin",
                "swift-linux", "swift-windows",
                "swift-iso-9945", "swift-apple-darwin", "swift-linux-kernel",
                "swift-microsoft-windows-32", "swift-windows-standard",
                "swift-posix", "swift-darwin", "swift-linux", "swift-windows",
                "swift-kernel", "swift-strings", "swift-paths", "swift-ascii",
                "swift-systems", "swift-io", "swift-threads", "swift-environment",
                "swift-file-system",
            ] {
                let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                    in: "import Apple_Darwin",
                    file: "\(package)/Sources/Some Target/File.swift"
                )
                #expect(findings.isEmpty, "expected no finding inside \(package)")
            }
        }

        @Test
        func `a deeper checkout prefix before the stack package is still exempt`() {
            let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                in: "import POSIX_Kernel",
                file:
                    "checkouts/rule-codes/compositions/swift-kernel/Sources/Kernel/File.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a look-alike package name is NOT exempted`() {
            for path in [
                "swift-kernel-tools/Sources/Tools/File.swift",
                "swift-posix-extras/Sources/Extras/File.swift",
                "my-swift-darwin/Sources/Lib/File.swift",
            ] {
                let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                    in: "import POSIX_Kernel",
                    file: path
                )
                #expect(findings.count == 1, "expected a finding for \(path)")
            }
        }

        @Test
        func `a FILE named after a stack package is NOT exempted`() {
            let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                in: "import POSIX_Kernel",
                file: "Sources/Consumer/swift-posix.swift"
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`platform layer import Tests`.Unit {

        @Test
        func `Tests, Experiments and Examples roots are NOT flagged`() {
            for path in [
                "Tests/Consumer Tests/Client Tests.swift",
                "Experiments/Spike/Probe.swift",
                "Examples/Demo/main.swift",
            ] {
                let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                    in: "import Darwin_Kernel",
                    file: path
                )
                #expect(findings.isEmpty, "expected no finding for \(path)")
            }
        }

        @Test
        func `a package manifest is NOT flagged`() {
            for path in ["Package.swift", "Package@swift-6.0.swift", "Nested/Package.swift"] {
                let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                    in: "import POSIX_Kernel",
                    file: path
                )
                #expect(findings.isEmpty, "expected no finding for \(path)")
            }
        }

        @Test
        func `a hidden directory segment is NOT flagged`() {
            let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                in: "import POSIX_Kernel",
                file: ".build/checkouts/dep/Sources/Lib/File.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `main-target dirs merely CONTAINING gate names still fire`() {
            for path in [
                "Sources/TestKit/Helper.swift",
                "Sources/Consumer/Tests.swift",
                "Sources/Consumer/PackageInfo.swift",
            ] {
                let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                    in: "import POSIX_Kernel",
                    file: path
                )
                #expect(findings.count == 1, "expected a finding for \(path)")
            }
        }
    }

    extension `Lint.Rule Tests`.`platform layer import Tests`.Unit {
        @Test
        func `a stack package named without swift- is exempt`() {
            for package in ["kernel", "iso-9945", "microsoft-windows-32", "file-system", "posix", "io"] {
                let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                    in: "import Apple_Darwin",
                    file: "\(package)/Sources/Some Target/File.swift"
                )
                #expect(findings.isEmpty, "expected no finding inside \(package)")
            }
        }

        @Test
        func `a look-alike name without swift- is NOT exempted`() {
            for path in ["kernel-tools/Sources/Tools/File.swift", "consumer/Sources/Lib/File.swift"] {
                let findings = `Lint.Rule Tests`.`platform layer import Tests`.findings(
                    in: "import POSIX_Kernel",
                    file: path
                )
                #expect(findings.count == 1, "expected a finding for \(path)")
            }
        }
    }
#endif
