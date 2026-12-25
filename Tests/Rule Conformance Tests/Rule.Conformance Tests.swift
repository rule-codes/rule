#if Command
    import Rule
    import Path
    import Rule_Conformance
    import Testing

    @Suite
    struct `Rule.Conformance Tests` {
        static let source = """
            public struct Plain {
                public var x: Int
            }

            @frozen public struct Frozen: Sendable, Hashable {
                public var x: Int
            }

            @frozen public enum Either<Left, Right> {
                case left(Left)
                case right(Right)
            }

            extension Either: Sendable where Left: Sendable, Right: Sendable {}

            public enum Namespace {
                public struct Inner {}
                struct Hidden {}
            }

            public struct Boxed: Swift.Sendable, Equatable {}

            extension Plain: Swift.Equatable {}

            public extension Swift.String {
                struct Leading {}
            }

            #if canImport(SwiftUI)
                public struct Shown {}
            #endif

            #if hasFeature(Embedded)
                public struct Embedded {}
            #endif

            struct Internal {}
            """

        static let reading = Rule.Conformance.Reading(source, file: "Sources/Kit/Kit.swift")

        @Test
        func `public structs and enums with a value are read, namespaces and internal types are not`() {
            let names = Self.reading.resolved.map(\.name)
            #expect(names == ["Plain", "Frozen", "Either", "Namespace.Inner", "Boxed", "Swift.String.Leading", "Shown"])
            #expect(Self.reading.subjects.map(\.name).contains("Namespace"))
        }

        @Test
        func `the declaration and its extensions declare conformances`() throws {
            let subjects = Self.reading.resolved
            let plain = try #require(subjects.first { $0.name == "Plain" })
            #expect(plain.declares(.equatable))
            #expect(!plain.declares(.sendable))
            let frozen = try #require(subjects.first { $0.name == "Frozen" })
            #expect(frozen.frozen)
            #expect(frozen.declares(.equatable))
            #expect(frozen.declares(.hashable))
            #expect(frozen.sendableWritten)
            let either = try #require(subjects.first { $0.name == "Either" })
            #expect(either.declares(.sendable))
            #expect(!either.sendableWritten)
            #expect(either.parameters == ["Left", "Right"])
        }

        @Test
        func `Sendable under a trait's clause is a declaration, and not one that is written without a condition`() throws {
            let source = """
                @frozen public struct Coded: Hashable { public let raw: Int }
                @frozen public struct Plain: Hashable { public let raw: Int }
                @frozen public struct Hosted: Hashable { public let raw: Int }
                #if Coder
                    extension Coded: Sendable {}
                #endif
                extension Plain: Sendable {}
                #if os(Linux)
                    extension Hosted: Sendable {}
                #endif
                """
            let subjects = Rule.Conformance.Reading(source, file: "Sources/Kit/Kit.swift").resolved
            #expect(subjects.map(\.name) == ["Coded", "Plain", "Hosted"])
            #expect(subjects.allSatisfy { $0.declares(.sendable) })
            #expect(subjects.map(\.sendableWritten) == [false, true, true])
        }

        @Test
        func `a type that stores a weak or unowned reference is asked Sendable alone`() {
            let subjects = Rule.Conformance.Reading(
                """
                public struct Weak { public weak var value: AnyObject? }
                public struct Unowned { private unowned let value: AnyObject }
                public struct Trapping { unowned(unsafe) let value: AnyObject }
                public struct Conditional {
                    #if canImport(SwiftUI)
                        weak var value: AnyObject?
                    #endif
                }
                public struct Plain {
                    let value: AnyObject
                    static weak var shared: AnyObject?
                    var computed: AnyObject? {
                        weak var local = value
                        return local
                    }
                }
                """,
                file: "Sources/Held.swift"
            ).resolved
            for subject in subjects {
                let asked = Rule.Conformance.Name.allCases.filter(subject.asks)
                #expect(asked == (subject.name == "Plain" ? Rule.Conformance.Name.allCases : [.sendable]), "\(subject.name)")
            }
            #expect(subjects.map(\.name) == ["Weak", "Unowned", "Trapping", "Conditional", "Plain"])
        }

        @Test
        func `a type with a deinit is asked Sendable alone`() {
            let subjects = Rule.Conformance.Reading(
                """
                public struct Token: ~Copyable {
                    var id: Int
                    deinit {}
                }
                public struct Guarded: ~Copyable {
                    #if os(Linux)
                        deinit {}
                    #endif
                }
                public struct Outer {
                    public struct Inner: ~Copyable { deinit {} }
                }
                """,
                file: "Sources/Held.swift"
            ).resolved
            for subject in subjects {
                let asked = Rule.Conformance.Name.allCases.filter(subject.asks)
                #expect(asked == (subject.name == "Outer" ? Rule.Conformance.Name.allCases : [.sendable]), "\(subject.name)")
            }
            #expect(subjects.map(\.name) == ["Token", "Guarded", "Outer", "Outer.Inner"])
        }

        @Test
        func `a type under a platform clause keeps its condition`() throws {
            let shown = try #require(Self.reading.resolved.first { $0.name == "Shown" })
            #expect(shown.condition == "(canImport(SwiftUI))")
        }

        @Test
        func `the probe writes each generic parameter as Int and a target's type through its module`() throws {
            let subjects = Self.reading.resolved
            let either = try #require(subjects.first { $0.name == "Either" })
            let leading = try #require(subjects.first { $0.name == "Swift.String.Leading" })
            let inner = try #require(subjects.first { $0.name == "Namespace.Inner" })
            #expect(Self.reading.expression(of: either, module: "Kit") == "Kit::Either<Swift.Int, Swift.Int>")
            #expect(Self.reading.expression(of: leading, module: "Kit") == "Swift.String.Leading")
            #expect(Self.reading.expression(of: inner, module: "Kit") == "Kit::Namespace.Inner")
            #expect(Self.reading.parameters(of: either) == ["Left", "Right"])
        }

        @Test
        func `the probe asks each question on its own line, under the type's condition`() throws {
            let shown = try #require(Self.reading.resolved.first { $0.name == "Shown" })
            let plain = try #require(Self.reading.resolved.first { $0.name == "Plain" })
            let questions = [
                Rule.Conformance.Question(subject: plain, conformance: .sendable, type: "Kit::Plain"),
                Rule.Conformance.Question(subject: shown, conformance: .hashable, type: "Kit::Shown"),
            ]
            let probe = Rule.Conformance.Probe(imports: ["Kit"], questions: questions)
            let lines = probe.text.split(separator: "\n", omittingEmptySubsequences: false)
            let asked = try #require(probe.lines.first { $0.value == questions[0] }?.key)
            #expect(lines[asked - 1] == "    ask(sendable: Kit::Plain.self)")
            let placed = probe.lines.filter { $0.value == questions[1] }.keys.sorted()
            #expect(placed.map { lines[$0 - 1] } == ["    ask(hashable: Kit::Shown.self)", "    #warning(\"absent on this platform\")"])
            #expect(lines[placed[0] - 2] == "    #if (canImport(SwiftUI))")
        }

        @Test
        func `the compiler's diagnostics answer the questions`() throws {
            let output = """
                \u{1B}[1m/tmp/p/Sources/ConformanceProbe/Probe.swift:8:5: \u{1B}[1;31merror: \u{1B}[1;39mtype 'Plain' does not conform to the 'Sendable' protocol\u{1B}[0;0m
                   |     `- error: type 'Plain' does not conform to the 'Sendable' protocol
                /tmp/p/Sources/ConformanceProbe/Probe.swift:9:5: error: global function 'ask(equatable:)' requires that 'Plain' conform to 'Equatable'
                /tmp/p/Sources/ConformanceProbe/Probe.swift:10:21: error: cannot find 'Kit::Nope' in scope
                /tmp/p/Sources/ConformanceProbe/Probe.swift:12:14: warning: absent on this platform
                """
            let diagnostics = Rule.Conformance.Diagnostic.all(in: output)
            #expect(diagnostics.map(\.line) == [8, 9, 10, 12])
            #expect(diagnostics[0].file == "/tmp/p/Sources/ConformanceProbe/Probe.swift")
            let plain = try #require(Self.reading.resolved.first { $0.name == "Plain" })
            let sendable = Rule.Conformance.Question(subject: plain, conformance: .sendable, type: "Kit::Plain")
            let equatable = Rule.Conformance.Question(subject: plain, conformance: .equatable, type: "Kit::Plain")
            #expect(Rule.Conformance.Answer.reading([diagnostics[0]], question: sendable) == .missing)
            #expect(Rule.Conformance.Answer.reading([diagnostics[1]], question: equatable) == .missing)
            #expect(Rule.Conformance.Answer.reading([diagnostics[2]], question: equatable) == .unknown("cannot find 'Kit::Nope' in scope"))
            #expect(Rule.Conformance.Answer.reading([diagnostics[3]], question: equatable) == .absent)
            #expect(Rule.Conformance.Answer.reading([], question: equatable) == nil)
        }

        @Test
        func `a failed Sendable conformance names its type`() {
            let diagnostics = Rule.Conformance.Diagnostic.all(
                in: "/p/Sources/Kit/Kit.swift:6:35: error: stored property 'k' of 'Sendable'-conforming struct 'Holder' has non-Sendable type 'K'"
            )
            #expect(diagnostics.first?.sendableSubject == "Holder")
        }

        @Test
        func `an addition is conditional on each generic parameter and keeps the type's condition`() throws {
            let subjects = Self.reading.resolved
            let either = try #require(subjects.first { $0.name == "Either" })
            let shown = try #require(subjects.first { $0.name == "Shown" })
            let additions = [
                Rule.Conformance.Addition(subject: either, conformance: .equatable, parameters: ["Left", "Right"]),
                Rule.Conformance.Addition(subject: shown, conformance: .sendable, parameters: []),
            ]
            let appended = Rule.Conformance.Addition.appended(additions, to: "struct A {}\n")
            #expect(
                appended.text == """
                    struct A {}

                    extension Either: Swift.Equatable where Left: Swift.Equatable, Right: Swift.Equatable {}
                    #if (canImport(SwiftUI))
                    extension Shown: Swift.Sendable {}
                    #endif

                    """
            )
            #expect(appended.lines == [3: additions[0], 5: additions[1]])
        }

        @Test
        func `an unconditional Sendable is taken out of a declaration and an extension`() {
            let text = """
                @frozen public struct A: Sendable {}
                public struct B: Hashable, Swift.Sendable {}
                public struct C: Sendable, Hashable {}
                public struct D: @unchecked Sendable {}
                public struct E: Sendable {}
                extension F: Sendable {}
                extension G: Sendable where T: Sendable {}
                """
            let removed = Rule.Conformance.text(removingSendableFrom: text, keys: ["A", "B", "C", "D", "F", "G"])
            #expect(
                removed == """
                    @frozen public struct A {}
                    public struct B: Hashable {}
                    public struct C: Hashable {}
                    public struct D: @unchecked Sendable {}
                    public struct E: Sendable {}
                    extension F {}
                    extension G: Sendable where T: Sendable {}
                    """
            )
        }

        @Test
        func `a key has no backticks, Swift prefix or module selector`() {
            #expect(Rule.Conformance.key("Swift.String.`Leading`") == "String.Leading")
            #expect(Rule.Conformance.key("Either::Either.Left") == "Either.Left")
        }

        @Test
        func `a generic parameter gets a type that meets its requirement`() throws {
            let reading = Rule.Conformance.Reading(
                """
                public struct Map<Value, Failure: Swift.Error> {}
                public struct Tolerance<Scalar> where Scalar: BinaryFloatingPoint {}
                extension Swift.ArraySlice {
                    public struct Checkpoint {}
                }
                public enum Error {
                    public struct Code {}
                }
                """,
                file: "Sources/Kit/Kit.swift"
            )
            let names = reading.resolved.map { reading.expression(of: $0, module: "Error") }
            #expect(
                names == [
                    "Error::Map<Swift.Int, Swift.Never>", "Error::Tolerance<Swift.Double>", "Swift.ArraySlice<Swift.Int>.Checkpoint", "Error.Code",
                ]
            )
        }
    }

    extension `Rule.Conformance Tests` {
        static let written = """
            public struct Plain {
                public var x: Int
            }

            public struct Boxed: Equatable, Sendable {}

            extension Plain: Sendable {}

            public enum Mode: Hashable {
                case on
            }

            """

        static func change(_ name: String, _ conformance: Rule.Conformance.Name, removal: Bool) throws -> Rule.Conformance.Change {
            let reading = Rule.Conformance.Reading(Self.written, file: "Sources/Kit/Kit.swift")
            let subject = try #require(reading.resolved.first { $0.name == name })
            return removal
                ? .removal(.init(subject: subject, conformance: conformance, type: "Kit::\(name)"))
                : .addition(.init(subject: subject, conformance: conformance, parameters: []))
        }

        @Test
        func `a removed Sendable leaves the declaration and takes an extension that names only it`() throws {
            let changes = [try Self.change("Plain", .sendable, removal: true), try Self.change("Boxed", .sendable, removal: true)]
            let text = Rule.Conformance.Change.text(Self.written, file: "Sources/Kit/Kit.swift", applying: changes)
            #expect(
                text == """
                    public struct Plain {
                        public var x: Int
                    }

                    public struct Boxed: Equatable {}

                    public enum Mode: Hashable {
                        case on
                    }

                    """
            )
        }

        @Test
        func `an added conformance is appended to the file of its type's declaration only`() throws {
            let change = try Self.change("Mode", .sendable, removal: false)
            let text = Rule.Conformance.Change.text(Self.written, file: "Sources/Kit/Kit.swift", applying: [change])
            #expect(text == Self.written + "\nextension Mode: Swift.Sendable {}\n")
            #expect(Rule.Conformance.Change.text(Self.written, file: "Sources/Kit/Other.swift", applying: [change]) == Self.written)
        }

        @Test(.timeLimit(.minutes(1)))
        func `a change that does not build is left out with its reason and the others are written`() async throws {
            let failing = try Self.change("Plain", .hashable, removal: false)
            let changes = [
                try Self.change("Mode", .sendable, removal: false), failing,
                try Self.change("Plain", .sendable, removal: true), try Self.change("Boxed", .hashable, removal: false),
            ]
            var tried: [[Rule.Conformance.Change]] = []
            let settled = await Rule.Conformance.Change.settled(changes) { attempt async -> String? in
                tried.append(attempt)
                return attempt.contains(failing) ? "it does not build: Kit.swift:1: type 'Plain' does not conform to protocol 'Hashable'" : nil
            }
            #expect(settled.kept == [changes[0], changes[2], changes[3]])
            #expect(settled.refused == [failing: "it does not build: Kit.swift:1: type 'Plain' does not conform to protocol 'Hashable'"])
            #expect(tried.count == 5)
            #expect(await Rule.Conformance.Change.settled(changes) { _ async -> String? in nil }.kept == changes)
        }

        @Test
        func `a parameter constrained to a class is given a class`() throws {
            let reading = Rule.Conformance.Reading(
                """
                public final class Base {}
                public struct Weak<Value: AnyObject> {}
                public struct Held<Value> where Value: Base {}
                public struct Plain<Value: Sendable> {}
                """,
                file: "Sources/Kit/Kit.swift"
            )
            let subjects = reading.resolved
            #expect(subjects.map { reading.expression(of: $0, module: "Kit") } == ["Kit::Weak<ProbeObject>", "Kit::Held<Base>", "Kit::Plain<Swift.Int>"])
            #expect(subjects.map(reading.classed) == [true, true, false])
            #expect(Rule.Conformance.Probe(imports: ["Kit"], questions: []).text.contains("final class ProbeObject: Swift.Sendable, Swift.Hashable"))
        }
    }
#endif
