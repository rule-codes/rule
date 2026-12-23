#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule
    import Testing

    @testable import Rule_Linter_Rule_Platform

    extension `Lint.Rule Tests` {
        @Suite
        struct `platform one system Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`platform one system Tests` {
        static let rule = Lint.Rule.`platform one system`(in: Rule.Repository.Standing(layer: .standard))

        static func findings(
            in source: Swift::String,
            file: Swift::String = "Sources/ISO 9945 Kernel File/Flush.swift",
            layer: Rule.Repository.Layer? = .standard
        ) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`platform one system`(in: Rule.Repository.Standing(layer: layer)).observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`platform one system Tests`.Unit {
        @Test
        func `each control of the standard yields its declared count`() {
            for control in `Lint.Rule Tests`.`platform one system Tests`.rule.controls {
                let findings = `Lint.Rule Tests`.`platform one system Tests`.findings(in: control.source, file: control.path.portable)
                #expect(findings.count == control.expectation.count, "\(control.id.underlying)")
            }
        }

        @Test
        func `full and barrier fsync for Darwin only are found`() {
            let source = """
                extension Flush {
                    #if canImport(Glibc) || canImport(Musl)
                        @_spi(Syscall)
                        public static func fdatasync(fd: Int32) throws(Error) {}
                    #endif

                    #if canImport(Darwin)
                        @_spi(Syscall)
                        public static func fullFsync(fd: Int32) throws(Error) {}

                        @_spi(Syscall)
                        public static func barrierFsync(fd: Int32) throws(Error) {}
                    #endif
                }
                """
            let names = `Lint.Rule Tests`.`platform one system Tests`.findings(in: source).map(\.message)
            #expect(names.count == 3)
            #expect(names.contains { $0.contains("fullFsync(fd:)") })
            #expect(names.contains { $0.contains("barrierFsync(fd:)") })
        }

        @Test
        func `the memory advice of one system and SO_NOSIGPIPE are found`() {
            let advice = """
                #if canImport(Glibc) || canImport(Musl)
                    extension Memory.Map.Advice {
                        public static var hugePage: Self { Self(rawValue: MADV_HUGEPAGE) }
                        public static var noHugePage: Self { Self(rawValue: MADV_NOHUGEPAGE) }
                    }
                #endif
                """
            #expect(`Lint.Rule Tests`.`platform one system Tests`.findings(in: advice).count == 2)
            let option = """
                extension Option.Name {
                    public static let type = Self(rawValue: SO_TYPE)
                    #if canImport(Darwin)
                        public static let noSIGPIPE = Self(rawValue: SO_NOSIGPIPE)
                    #endif
                }
                """
            #expect(`Lint.Rule Tests`.`platform one system Tests`.findings(in: option).count == 1)
        }

        @Test
        func `a package of another layer is not judged`() {
            let source = "#if canImport(Darwin)\npublic func fullFsync() {}\n#endif"
            #expect(`Lint.Rule Tests`.`platform one system Tests`.findings(in: source, layer: .system).isEmpty)
            #expect(`Lint.Rule Tests`.`platform one system Tests`.findings(in: source, layer: nil).isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`platform one system Tests`.`Edge Case` {
        @Test
        func `a checkout under a hidden folder is judged by its path in the package`() {
            let source = "#if canImport(Darwin)\n    public func fullFsync(fd: Int32) {}\n#endif"
            let parsed = Lint.Source.parsed(
                from: source,
                file: "/__w/.github/.github/work/lintfleet/iso-9945/Sources/ISO 9945 Kernel File/Flush.swift",
                path: Path::Path(stringLiteral: "Sources/ISO 9945 Kernel File/Flush.swift")
            )
            let rule = Lint.Rule.`platform one system`(in: Rule.Repository.Standing(layer: .standard))
            #expect(rule.observe(parsed, .warning).findings.count == 1)
        }

        @Test
        func `a declaration in both clauses under other labels is found`() {
            let source = "#if os(macOS)\npublic func read(into: Int) {}\n#else\npublic func read(to: Int) {}\n#endif"
            #expect(`Lint.Rule Tests`.`platform one system Tests`.findings(in: source).count == 1)
        }

        @Test
        func `a private member of a public extension is not found`() {
            let source = "#if os(Linux)\npublic extension Flush {\nprivate static func helper() {}\nstatic func shown() {}\n}\n#endif"
            #expect(`Lint.Rule Tests`.`platform one system Tests`.findings(in: source).count == 1)
        }

        @Test
        func `a clause for two systems is no clause for one`() {
            let source = "#if os(macOS) || os(Linux)\npublic func fork() {}\n#endif"
            #expect(`Lint.Rule Tests`.`platform one system Tests`.findings(in: source).isEmpty)
        }

        @Test
        func `a test file is not read`() {
            let source = "#if os(Linux)\npublic func helper() {}\n#endif"
            #expect(`Lint.Rule Tests`.`platform one system Tests`.findings(in: source, file: "Tests/ISO 9945 Tests/Helper.swift").isEmpty)
        }
    }
#endif
