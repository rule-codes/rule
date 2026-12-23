#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Manifest
    @testable import Rule_Linter_Rule_Platform

    extension `Lint.Rule Tests` {
        @Suite
        struct `c library selection Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`c library selection Tests` {
        static func observation(
            _ source: Swift::String,
            file: Swift::String = "Sources/Linux Kernel/Descriptor.swift",
            layer: Rule.Repository.Layer? = .system
        ) -> Lint.Rule.Observation {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`c library selection`(in: Rule.Repository.Standing(layer: layer)).observe(parsed, .warning)
        }

        static func repaired(_ source: Swift::String) -> Swift::String? {
            `Platform C Library Selection`.repaired(Parser.parse(source: source), library: "ISO_9945_C_Library")
        }
    }

    extension `Lint.Rule Tests`.`c library selection Tests`.Unit {
        @Test(arguments: [Rule.Repository.Layer?.some(.standard), nil])
        func `each control yields its declared count`(layer: Rule.Repository.Layer?) {
            for control in Lint.Rule.`c library selection`(in: Rule.Repository.Standing(layer: layer)).controls {
                let observation = `Lint.Rule Tests`.`c library selection Tests`.observation(
                    control.source,
                    file: control.path.portable,
                    layer: layer
                )
                #expect(observation.findings.count == control.expectation.count, "\(control.id.underlying)")
                #expect(observation.applicability == control.applicability, "\(control.id.underlying)")
            }
        }

        @Test
        func `an import and a qualified call become one import and one call`() {
            let source = """
                #if os(Linux)
                    #if canImport(Glibc)
                        internal import Glibc
                    #elseif canImport(Musl)
                        internal import Musl
                    #endif

                    func value(_ fd: Int32) -> Int {
                        #if canImport(Glibc)
                            let count = unsafe Glibc.read(fd)
                        #elseif canImport(Musl)
                            let count = unsafe Musl.read(fd)
                        #endif
                        return count
                    }
                #endif
                """
            #expect(
                `Lint.Rule Tests`.`c library selection Tests`.repaired(source) == """
                    #if os(Linux)
                        internal import ISO_9945_C_Library

                        func value(_ fd: Int32) -> Int {
                            let count = unsafe ISO_9945_C_Library.read(fd)
                            return count
                        }
                    #endif
                    """
            )
        }

        @Test
        func `the module comes from the target's own dependency`() {
            let graph = Manifest.Graph(
                tree: Parser.parse(
                    source: """
                        let package = Package(
                            name: "linux-kernel",
                            targets: [
                                .target(name: "Linux Kernel", dependencies: [.product(name: "ISO 9945 C Library", package: "iso-9945")]),
                                .target(name: "Linux Kernel Thread", dependencies: [.target(name: "Linux Kernel")]),
                            ]
                        )
                        """
                )
            )
            #expect(`Platform C Library Selection`.library(at: Path::Path(stringLiteral: "Sources/Linux Kernel/A.swift"), in: graph) == "ISO_9945_C_Library")
            #expect(`Platform C Library Selection`.library(at: Path::Path(stringLiteral: "Sources/Linux Kernel Thread/A.swift"), in: graph) == nil)
        }
    }

    extension `Lint.Rule Tests`.`c library selection Tests`.`Edge Case` {
        @Test
        func `a selection beside the import it repeats goes away`() {
            let source = """
                internal import ISO_9945_C_Library
                #if canImport(Glibc)
                    internal import Glibc
                #elseif canImport(Android)
                    internal import Android
                #endif
                """
            #expect(`Lint.Rule Tests`.`c library selection Tests`.repaired(source) == "internal import ISO_9945_C_Library\n")
        }

        @Test
        func `a call in a file without the import is not repaired`() {
            let source = """
                func close(_ fd: Int32) -> Int32 {
                    #if canImport(Darwin)
                        return Darwin.close(fd)
                    #elseif canImport(Glibc)
                        return Glibc.close(fd)
                    #elseif canImport(Musl)
                        return Musl.close(fd)
                    #endif
                }
                """
            #expect(`Lint.Rule Tests`.`c library selection Tests`.observation(source).findings.count == 1)
            #expect(`Lint.Rule Tests`.`c library selection Tests`.repaired(source) == nil)
        }

        @Test
        func `a call for Glibc and Musl outside a Linux branch is not found`() {
            let source = """
                func pause() {
                    #if canImport(Glibc)
                        Glibc.pause()
                    #elseif canImport(Musl)
                        Musl.pause()
                    #endif
                }
                """
            #expect(`Lint.Rule Tests`.`c library selection Tests`.observation(source).findings.isEmpty)
            #expect(`Lint.Rule Tests`.`c library selection Tests`.observation("#if os(Linux)\n\(source)\n#endif").findings.count == 1)
        }
    }
#endif
