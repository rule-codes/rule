#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule
    import Testing

    @testable import Rule_Linter_Rule_Platform

    extension `Lint.Rule Tests` {
        @Suite
        struct `platform standard name Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`platform standard name Tests` {
        static func rule(_ layer: Rule.Repository.Layer? = .standard) -> Lint.Rule {
            Lint.Rule.`platform standard name`(in: .init(name: "iso-9945"), standing: Rule.Repository.Standing(layer: layer))
        }

        static func findings(
            in source: Swift::String,
            file: Swift::String = "Sources/ISO 9945 Kernel Clock/Clock.swift",
            layer: Rule.Repository.Layer? = .standard
        ) -> [Diagnostic.Record] {
            rule(layer).observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`platform standard name Tests`.Unit {
        @Test
        func `each control of the standard yields its declared count`() {
            for control in `Lint.Rule Tests`.`platform standard name Tests`.rule().controls {
                let findings = `Lint.Rule Tests`.`platform standard name Tests`.findings(in: control.source, file: control.path.portable)
                #expect(findings.count == control.expectation.count, "\(control.id.underlying)")
            }
        }

        @Test
        func `the names of one system are found, those of the standard are not`() {
            let source = """
                func flush(_ fd: Int32) {
                    _ = fcntl(fd, F_FULLFSYNC)
                    _ = fcntl(fd, F_BARRIERFSYNC)
                    _ = setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, nil, 0)
                    _ = madvise(nil, 0, MADV_HUGEPAGE)
                    _ = posix_madvise(nil, 0, POSIX_MADV_WILLNEED)
                    _ = clock_gettime(CLOCK_BOOTTIME, nil)
                    _ = posix_spawn_file_actions_addclosefrom_np(nil, 3)
                }
                """
            let names = `Lint.Rule Tests`.`platform standard name Tests`.findings(in: source).map(\.message)
            for name in ["F_FULLFSYNC", "F_BARRIERFSYNC", "SO_NOSIGPIPE", "MADV_HUGEPAGE", "CLOCK_BOOTTIME", "posix_spawn_file_actions_addclosefrom_np"] {
                #expect(names.contains { $0.contains("`\(name)`") }, "\(name)")
            }
            #expect(names.count == 6)
        }

        @Test
        func `a package of another layer is not judged`() {
            let source = "let flag = F_FULLFSYNC"
            #expect(`Lint.Rule Tests`.`platform standard name Tests`.findings(in: source, layer: .joined).isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`platform standard name Tests`.`Edge Case` {
        @Test
        func `a checkout under a hidden folder is judged by its path in the package`() {
            let parsed = Lint.Source.parsed(
                from: "func now() -> UInt64 { clock_gettime_nsec_np(CLOCK_UPTIME_RAW) }",
                file: "/__w/.github/.github/work/lintfleet/iso-9945/Sources/ISO 9945 Kernel Clock/Clock.swift",
                path: Path::Path(stringLiteral: "Sources/ISO 9945 Kernel Clock/Clock.swift")
            )
            #expect(`Lint.Rule Tests`.`platform standard name Tests`.rule().observe(parsed, .warning).findings.count == 2)
        }

        @Test
        func `a Swift name in camel case or a name without an underscore is not read`() {
            let source = "let fullFsync = kqueue()\nlet Mixed_Name = 1"
            #expect(`Lint.Rule Tests`.`platform standard name Tests`.findings(in: source).isEmpty)
        }

        @Test
        func `an import is not read`() {
            #expect(`Lint.Rule Tests`.`platform standard name Tests`.findings(in: "import ISO_9945_Shims").isEmpty)
        }
    }
#endif
