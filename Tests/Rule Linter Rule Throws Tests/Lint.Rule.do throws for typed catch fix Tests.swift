#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Throws

    extension `Lint.Rule Tests` {
        @Suite
        struct `do throws for typed catch fix Tests` {
            static func fixed(_ source: Swift::String) -> Swift::String? {
                throwsDoCatchTypedFixed(Lint.Source.parsed(from: source, file: "Sources/X/Test.swift"))
            }

            static func findings(_ source: Swift::String) -> Swift::Int {
                Lint.Rule.`do throws for typed catch`.observe(
                    Lint.Source.parsed(from: source, file: "Sources/X/Test.swift"),
                    .warning
                ).findings.count
            }

            static func declines(_ source: Swift::String, sourceLocation: Testing.SourceLocation = #_sourceLocation) {
                #expect(findings(source) > 0, "fixture must fire", sourceLocation: sourceLocation)
                #expect(fixed(source) == nil, sourceLocation: sourceLocation)
                #expect(
                    Lint.Rule.`do throws for typed catch`.repair(
                        Lint.Source.parsed(from: source, file: "Sources/X/Test.swift")
                    ) == .unchanged,
                    sourceLocation: sourceLocation
                )
            }
        }
    }

    extension `Lint.Rule Tests`.`do throws for typed catch fix Tests` {
        @Test
        func `the error type of the one function called is written on the do`() {
            let source = """
                func load() throws(Failure) {}

                func run() {
                    do {
                        try load()
                    } catch {
                        print(error)
                    }
                }
                """
            #expect(Self.findings(source) == 1)
            let output = Self.fixed(source)
            #expect(output == source.replacing("do {", with: "do throws(Failure) {"))
            #expect(output.map(Self.findings) == 0)
            #expect(
                Lint.Rule.`do throws for typed catch`.repair(
                    Lint.Source.parsed(from: source, file: "Sources/X/Test.swift")
                )
                    == .edits([
                        .rewrite(
                            path: "Sources/X/Test.swift",
                            contents: source.replacing("do {", with: "do throws(Failure) {")
                        )
                    ])
            )
        }

        @Test
        func `methods of the same type, called bare and on self, state the type`() {
            let source = """
                struct Store {
                    func read() throws(Store.Failure) -> Int { 1 }
                    func write(_ value: Int) throws(Store.Failure) {}
                    func run() {
                        do {
                            let value = try read()
                            try self.write(value)
                        } catch {
                            print(error)
                        }
                    }
                }
                """
            #expect(Self.fixed(source) == source.replacing("do {", with: "do throws(Store.Failure) {"))
        }

        @Test
        func `two functions with two error types leave the do`() {
            Self.declines(
                """
                func a() throws(One) {}
                func b() throws(Two) {}
                func run() {
                    do {
                        try a()
                        try b()
                    } catch {
                        print(error)
                    }
                }
                """
            )
        }

        @Test
        func `a function the file does not declare leaves the do`() {
            Self.declines(
                """
                func run() {
                    do {
                        try elsewhere()
                    } catch {
                        print(error)
                    }
                }
                """
            )
        }

        @Test
        func `a method of another type with the same name leaves the do`() {
            Self.declines(
                """
                struct Other {
                    func load() throws(Failure) {}
                }
                struct Runner {
                    func run() {
                        do {
                            try load()
                        } catch {
                            print(error)
                        }
                    }
                }
                """
            )
        }

        @Test
        func `a call inside the arguments leaves the do`() {
            Self.declines(
                """
                func load(_ value: Int) throws(Failure) {}
                func run() {
                    do {
                        try load(compute())
                    } catch {
                        print(error)
                    }
                }
                """
            )
        }

        @Test
        func `a throw in the body leaves the do`() {
            Self.declines(
                """
                func load() throws(Failure) {}
                func run() {
                    do {
                        try load()
                        throw Other()
                    } catch {
                        print(error)
                    }
                }
                """
            )
        }

        @Test
        func `a catch that tests the error's type leaves the do`() {
            Self.declines(
                """
                func load() throws(Failure) {}
                func run() {
                    do {
                        try load()
                    } catch {
                        if error is Failure { print(error) }
                    }
                }
                """
            )
        }

        @Test
        func `an untyped function of the same name leaves the do`() {
            Self.declines(
                """
                func load() throws(Failure) {}
                func load(_ value: Int) throws {}
                func run() {
                    do {
                        try load()
                    } catch {
                        print(error)
                    }
                }
                """
            )
        }
    }
#endif
