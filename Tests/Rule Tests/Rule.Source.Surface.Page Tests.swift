#if Command
    import Git
    import Rule
    import Rule_Source
    import Source_Measurement
    import Testing

    @Suite struct `Rule.Source.Surface.Page Tests` {
        static let upstream = Rule.Source.Surface.upstream(
            of: [
                (
                    path: "Sources/Combine/Future.swift",
                    text: """
                    public import Foundation

                    public final class Future<Output> {
                        public typealias Promise = (Result<Output, Error>) -> Void
                        public init(_ attempt: @escaping (@escaping Promise) -> Void) {}
                        public func request(_ count: Int) throws {}
                    }

                    public struct Demand {
                        public func drop(_ count: Int) {}
                    }

                    @available(*, deprecated, renamed: "Demand")
                    public typealias Need = Demand

                    @available(*, deprecated, renamed: "Demand.none")
                    extension Demand: ExpressibleByNilLiteral {
                        public init(nilLiteral: ()) {}
                    }

                    public extension Demand {
                        static func take(_ count: Swift.Int) -> Demand { Demand() }
                    }

                    extension Subscribers {
                        public struct Quota {
                            public static func plus(_ lhs: Quota, _ rhs: Int) -> Quota { lhs }
                            public func join(_ ticket: Ticket, _ count: Int) {}
                        }
                        public struct Ticket {}
                    }
                    """
                ),
                (
                    path: "Sources/Combine/Yield.swift",
                    text: """
                    extension Task where Success == Never, Failure == Never {
                        public static func megaYield(count: Int) async {}
                        public static func settle() async {}
                        static func quietYield() async {}
                    }
                    """
                ),
                (path: "Sources/Shim/Shim.swift", text: "@_exported import Combine\n"),
                (
                    path: "Sources/Combine/Isolated.swift",
                    text: """
                    public final class Isolated<Value> {
                        private let lock = NSRecursiveLock()
                    }

                    public struct Values {
                        private final class Cache {
                            let lock: NSRecursiveLock
                            init() { self.lock = NSRecursiveLock() }
                        }
                    }
                    """
                ),
            ]
        )

        static func passes(
            _ rule: Swift.String,
            at word: Swift.String,
            in text: Swift.String,
            path: Git.Path = "Sources/Combine/Fork.swift"
        ) -> Swift.Bool {
            let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
            for (index, line) in lines.enumerated() {
                guard let found = line.indices.first(where: { line[$0...].hasPrefix(word) }) else { continue }
                return Rule.Source.Surface.Page(path: path, text: text).passes(
                    rule: rule,
                    line: index + 1,
                    column: line.utf8.distance(from: line.startIndex, to: found) + 1,
                    in: upstream
                )
            }
            return false
        }

        @Test func `a parameter of the upstream's public signature passes`() {
            let text = """
                public struct Demand {
                    public func drop(_ count: Swift.Int) {}
                }
                """
            #expect(Self.passes("int public parameter", at: "Int", in: text))
        }

        @Test func `a closure type of the upstream's public typealias passes`() {
            let text = """
                public final class Future<Output> {
                    public typealias Promise = (Result<Output, any Error>) -> Void
                }
                """
            #expect(Self.passes("callback result over throws thunk", at: "Result", in: text))
        }

        @Test func `a signature the fork wrote itself is found`() {
            let text = """
                public struct Demand {
                    public func keep(_ count: Int) {}
                    public func drop(_ count: Int, all: Bool) {}
                    func drop(_ count: Int) {}
                }
                """
            #expect(!Self.passes("int public parameter", at: "Int", in: text))
            #expect(!Self.passes("bool public parameter", at: "Bool", in: text))
        }

        @Test func `an internal declaration with the upstream's signature is found`() {
            let text = """
                struct Demand {
                    public func drop(_ count: Int) {}
                }
                """
            #expect(!Self.passes("int public parameter", at: "Int", in: text))
        }

        @Test func `a name or a body of the upstream's declaration is found`() {
            let text = """
                public struct Demand {
                    public func drop(_ count: Int) { let kept = try? count }
                }
                """
            #expect(!Self.passes("minimal type body", at: "drop", in: text))
            #expect(!Self.passes("try optional", at: "try", in: text))
        }

        static let original = Rule.Source.Surface.upstream(
            of: [
                (
                    path: "Sources/Metrics/Metrics.swift",
                    text: """
                    public enum System {
                        static func bootstrap(_ factory: Factory, validate: Bool) {}
                        init(stream: TextOutputStream & Sendable, next: [Factory]?, last: Factory?) {}
                    }
                    open class Text: Node {
                        public override func copy(clone: Node) -> Node { super.copy(clone: clone) }
                        public func each(_ body: (Int) -> ()) {}
                        override func hidden() { super.hidden() }
                    }
                    """
                ),
                (
                    path: "Sources/Metrics/Sample.swift",
                    text: """
                    #if canImport(UIKit)
                        import UIKit
                    #endif

                    struct Sample {
                        let lang: String
                        private let guarded = NSLock()
                        func request(_ path: String) {}
                    }
                    public struct Client {
                        private func send(_ path: String) {}
                    }
                    @_spi(Locking) public final class LockedBox<Value: Sendable>: Sendable {
                        private let value: Lock<Value>
                    }
                    final class Inner<Value> {
                        let value: Lock<Value>
                    }
                    """
                ),
            ],
            beside: ["Tests/Metrics Tests/Metrics.swift"]
        )

        static func passes(
            original rule: Swift.String,
            at word: Swift.String,
            in text: Swift.String,
            path: Git.Path = "Sources/Metrics/Elsewhere.swift"
        ) -> Swift.Bool {
            guard let found = text.firstRange(of: word) else { return false }
            let before = text[..<found.lowerBound]
            let line = before.count { $0 == "\n" } + 1
            let start = before.lastIndex(of: "\n").map { before.index(after: $0) } ?? before.startIndex
            return Rule.Source.Surface.Page(path: path, text: text).passes(
                rule: rule,
                line: line,
                column: before[start...].utf8.count + 1,
                in: original
            )
        }

        @Test func `the name of a file the upstream has passes, and the name of the fork's own file is found`() {
            for rule in ["extension file naming", "file name nested path", "bare file name", "test file suffix"] {
                for path: Git.Path in ["Sources/Metrics/Metrics.swift", "Tests/Metrics Tests/Metrics.swift"] {
                    #expect(Self.passes(original: rule, at: "extension", in: "extension Timer {}\n", path: path))
                }
                #expect(!Self.passes(original: rule, at: "extension", in: "extension Timer {}\n", path: "Sources/Metrics/Own.swift"))
            }
            #expect(
                !Self.passes(original: "single type per file", at: "struct", in: "struct Timer {}\n", path: "Sources/Metrics/Metrics.swift")
            )
        }

        @Test func `an existential parameter the upstream declares without any passes`() {
            let text = """
                extension System {
                    static func bootstrap(_ factory: any Factory, validate: Bool) {}
                    init(stream: any (TextOutputStream & Sendable), next: [any Factory]?, last: (any Factory)?) {}
                }
                """
            for word in ["any Factory, validate", "any (TextOutputStream", "any Factory]?", "any Factory)?"] {
                #expect(Self.passes(original: "existential parameter", at: word, in: text), "\(word)")
            }
        }

        @Test func `an existential parameter the fork adds is found`() {
            for member in [
                "static func bootstrap(_ factory: any Factory) {}",
                "static func bootstrap(_ factory: any Handler, validate: Bool) {}",
                "static func bootstrap(_ factory: Factory, validate: any Factory) {}",
                "static func own(_ factory: any Factory, validate: Bool) {}",
            ] {
                #expect(!Self.passes(original: "existential parameter", at: "any", in: "extension System {\n    \(member)\n}\n"), "\(member)")
            }
            let elsewhere = "extension Own {\n    static func bootstrap(_ factory: any Factory, validate: Bool) {}\n}\n"
            #expect(!Self.passes(original: "existential parameter", at: "any", in: elsewhere))
        }

        @Test func `an override the upstream declares passes, and one of the fork's own is found`() {
            let text = """
                open class Text: Node {
                    public override func copy(clone: Node) -> Node { super.copy(clone: clone) }
                    open override func own() { super.own() }
                    override func hidden() { super.hidden() }
                }
                """
            #expect(Self.passes(original: "unneeded_override", at: "public override", in: text))
            #expect(!Self.passes(original: "unneeded_override", at: "open override", in: text))
            #expect(!Self.passes(original: "unneeded_override", at: "override func hidden", in: text))
        }

        @Test func `the spelling of Void in the upstream's declaration passes, and in the fork's own is found`() {
            let text = """
                open class Text: Node {
                    public func each(_ body: (Int) -> ()) {}
                    public func all(_ block: (Int) -> ()) {}
                }
                """
            for rule in ["void_return", "ReturnVoidInsteadOfEmptyTuple"] {
                #expect(Self.passes(original: rule, at: "()) {}\n    public func all", in: text))
                #expect(!Self.passes(original: rule, at: "()) {}\n}", in: text))
            }
        }

        @Test func `an old name the upstream deprecates passes, and a rewrite of rule.codes is found`() {
            let kept = """
                @available(*, deprecated, renamed: "Demand")
                public typealias Need = Demand
                """
            let own = """
                @available(*, deprecated, message: "rewrite: Demand")
                public typealias Need = Demand
                """
            #expect(Self.passes("forwarder", at: "@available", in: kept))
            #expect(!Self.passes("forwarder", at: "@available", in: own))
        }

        @Test func `an old name the upstream deprecates on an extension passes`() {
            let text = """
                @available(*, deprecated, renamed: "Demand.none")
                extension Demand: ExpressibleByNilLiteral {}
                """
            #expect(Self.passes("forwarder", at: "@available", in: text))
        }

        @Test func `a signature passes that the fork qualifies with the module`() {
            let text = """
                public struct Demand {
                    public func drop(_ count: Swift::Int) {}
                }
                """
            #expect(Self.passes("int public parameter", at: "Swift", in: text))
        }

        @Test func `a signature passes that spells the type it stands in another way`() {
            for spelling in ["Self", "Subscribers.Quota"] {
                let text = """
                    extension Subscribers.Quota {
                        public static func plus(_ lhs: \(spelling), _ rhs: Int) -> \(spelling) { lhs }
                    }
                    """
                #expect(Self.passes("int public parameter", at: "Int", in: text))
            }
        }

        @Test func `a signature passes that qualifies a type beside the one it stands in`() {
            for spelling in ["Ticket", "Subscribers.Ticket"] {
                let text = """
                    extension Subscribers.Quota {
                        public func join(_ ticket: \(spelling), _ count: Int) {}
                    }
                    """
                #expect(Self.passes("int public parameter", at: "Int", in: text))
            }
        }

        @Test func `a signature with another type of the same last name is found`() {
            let text = """
                extension Subscribers.Quota {
                    public func join(_ ticket: Publishers.Ticket, _ count: Int) {}
                    public static func plus(_ lhs: Publishers.Quota, _ rhs: Int) -> Publishers.Quota { lhs }
                }
                """
            #expect(!Self.passes("int public parameter", at: "Int", in: text))
            #expect(!Self.passes("int public parameter", at: "rhs", in: text))
        }

        @Test func `a finding about the file that sits on an import line is found`() {
            #expect(!Self.passes("extension file naming", at: "public", in: "public import Foundation\n"))
        }

        @Test func `a Foundation import passes when the upstream's target has it, and an own one is found`() {
            #expect(Self.passes("foundation import", at: "Foundation", in: "public import Foundation\n"))
            #expect(Self.passes("foundation import", at: "Foundation", in: "internal import Foundation\n"))
            #expect(Self.passes("foundation import", at: "Foundation", in: "import Foundation\n"))
            #expect(!Self.passes("foundation import", at: "Foundation", in: "import FoundationNetworking\n"))
            let shim: Git.Path = "Sources/Shim/Shim.swift"
            #expect(!Self.passes("foundation import", at: "Foundation", in: "import Foundation\n", path: shim))
        }

        @Test func `a platform import passes when the upstream's target has it, and an own one is found`() {
            #expect(Self.passes("platform framework import", at: "public", in: "public import Foundation\n"))
            #expect(Self.passes("platform framework import", at: "import", in: "import Foundation\n"))
            #expect(!Self.passes("platform framework import", at: "public", in: "public import UIKit\n"))
            let conditional = "#if canImport(UIKit)\n    import UIKit\n#endif\n"
            #expect(Self.passes(original: "platform framework import", at: "import", in: conditional, path: "Sources/Metrics/Image.swift"))
            #expect(!Self.passes(original: "platform framework import", at: "import", in: conditional, path: "Sources/Own/Image.swift"))
        }

        @Test func `a stored property and a parameter the upstream declares without publishing pass as raw concepts`() {
            let text = """
                struct Sample {
                    let lang: String
                    func request(_ path: String) {}
                }
                public struct Client {
                    private func send(_ path: String) {}
                }
                """
            #expect(Self.passes(original: "raw concept", at: "lang", in: text))
            #expect(Self.passes(original: "raw concept", at: "_ path", in: text))
            let narrow = "public struct Client {\n    private func send(_ path: String) {}\n}\n"
            #expect(Self.passes(original: "raw concept", at: "_ path", in: narrow))
        }

        @Test func `a stored property and a parameter the fork adds are found as raw concepts`() {
            let text = """
                struct Sample {
                    let url: String
                    let lang: Substring
                    func request(_ path: String, retry: Int) {}
                }
                struct Own {
                    let lang: String
                }
                """
            #expect(!Self.passes(original: "raw concept", at: "url", in: text))
            #expect(!Self.passes(original: "raw concept", at: "lang: Substring", in: text))
            #expect(!Self.passes(original: "raw concept", at: "_ path", in: text))
            #expect(!Self.passes(original: "raw concept", at: "lang: String", in: text))
        }

        @Test func `a box class and a stored lock the upstream declares pass`() {
            let text = """
                @_spi(Locking) public final class LockedBox<Value: Sendable>: Sendable {
                    private let value: Lock<Value>
                }
                final class Inner<Value> {
                    let value: Lock<Value>
                }
                struct Sample {
                    private let guarded = NSLock()
                }
                """
            #expect(Self.passes(original: "nonstandard lock", at: "LockedBox", in: text))
            #expect(Self.passes(original: "nonstandard lock", at: "Inner", in: text))
            #expect(Self.passes(original: "nonstandard lock", at: "private let guarded", in: text))
        }

        @Test func `a box class and a stored lock the fork adds or changes are found`() {
            let text = """
                public final class OwnBox<Value> {
                    private let value: Lock<Value>
                }
                public final class Inner<Value> {
                    let value: Lock<Value>
                }
                struct Sample {
                    private let guarded = NSLock(named: "own")
                }
                """
            #expect(!Self.passes(original: "nonstandard lock", at: "OwnBox", in: text))
            #expect(!Self.passes(original: "nonstandard lock", at: "Inner", in: text))
            #expect(!Self.passes(original: "nonstandard lock", at: "private let guarded", in: text))
        }

        @Test func `an empty target passes when the upstream has it`() {
            let text = "@_exported import Combine\n"
            #expect(Self.passes("empty target", at: "@", in: text, path: "Sources/Shim/Shim.swift"))
            #expect(!Self.passes("empty target", at: "@", in: text, path: "Sources/Own/Own.swift"))
        }

        @Test func `the type an upstream's public extension names passes`() {
            let members = """
                public extension Demand {
                    static func take(_ count: Swift.Int) -> Demand { Demand() }
                }
                """
            let conformance = "extension Demand: ExpressibleByNilLiteral {}\n"
            #expect(Self.passes("architecture foundation type", at: "Demand", in: members))
            #expect(Self.passes("architecture foundation type", at: "Demand", in: conformance))
            #expect(!Self.passes("extension file naming", at: "Demand", in: conformance))
        }

        @Test func `the type of an extension the fork wrote itself is found`() {
            let own = """
                public extension Demand {
                    static func keep(_ count: Swift.Int) -> Demand { Demand() }
                }
                """
            let hidden = """
                extension Demand {
                    static func take(_ count: Swift.Int) -> Demand { Demand() }
                }
                """
            #expect(!Self.passes("architecture foundation type", at: "Demand", in: own))
            #expect(!Self.passes("architecture foundation type", at: "Demand", in: hidden))
            #expect(!Self.passes("architecture foundation type", at: "Demand", in: "extension Demand: Sendable {}\n"))
        }

        @Test func `a recursive lock passes in a type where the upstream stores one`() {
            let text = """
                public final class Isolated<Value> {
                    private let lock = NSRecursiveLock()
                }

                extension Values {
                    final class Cache {
                        var lock: NSRecursiveLock
                        init() { lock = NSRecursiveLock() }
                    }
                }
                """
            let path: Git.Path = "Sources/Combine/Elsewhere.swift"
            #expect(Self.passes("nonstandard lock", at: "private let", in: text, path: path))
            #expect(Self.passes("legacy lock", at: "NSRecursiveLock()", in: text, path: path))
            #expect(Self.passes("nonstandard lock", at: "var lock", in: text, path: path))
            #expect(Self.passes("legacy lock", at: "lock: NSRecursiveLock", in: text, path: path))
            #expect(Self.passes("legacy lock", at: "NSRecursiveLock() }", in: text, path: path))
        }

        @Test func `a recursive lock in the fork's own type is found`() {
            let text = """
                public final class Own {
                    private let lock = NSRecursiveLock()
                    public let other: NSRecursiveLock
                    func f() { let local = NSRecursiveLock() }
                }
                """
            #expect(!Self.passes("nonstandard lock", at: "private let", in: text))
            #expect(!Self.passes("legacy lock", at: "NSRecursiveLock()", in: text))
            #expect(!Self.passes("legacy lock", at: "other:", in: text))
            #expect(!Self.passes("legacy lock", at: "NSRecursiveLock() }", in: text))
        }

        @Test func `a local recursive lock and another lock are found in the upstream's type`() {
            let text = """
                public final class Isolated<Value> {
                    private let plain = NSLock()
                    func f() { let local = NSRecursiveLock() }
                }
                """
            #expect(!Self.passes("nonstandard lock", at: "private let", in: text))
            #expect(!Self.passes("legacy lock", at: "NSLock()", in: text))
            #expect(!Self.passes("legacy lock", at: "NSRecursiveLock()", in: text))
        }

        @Test func `a recursive lock still asks for its reason in a fork`() {
            let text = """
                public final class Isolated<Value> {
                    private let lock = NSRecursiveLock()
                }
                """
            #expect(!Self.passes("lock without reason", at: "private let", in: text))
        }

        static func yielding(_ member: Swift.String) -> Swift.String {
            """
            extension Task where Success == Never, Failure == Never {
                \(member)
            }
            """
        }

        @Test func `a yield in the upstream's public function that is named for yielding passes`() {
            let plain = Self.yielding("public static func megaYield(count: Int) async { await Task.yield() }")
            let detached = Self.yielding(
                """
                public static func megaYield(count: Int) async {
                        for _ in 0..<count { await Task.detached { await Task<Never, Never>.yield() }.value }
                    }
                """
            )
            #expect(Self.passes("task sleep", at: "Task.yield", in: plain))
            #expect(Self.passes("task sleep", at: "Task<Never", in: detached))
        }

        @Test func `a sleep in that function, and a yield anywhere else, is found`() {
            let sleep = Self.yielding("public static func megaYield(count: Int) async { try? await Task.sleep(nanoseconds: 1) }")
            #expect(!Self.passes("task sleep", at: "Task.sleep", in: sleep))
            for member in [
                "public static func settle() async { await Task.yield() }",
                "public static func ownYield() async { await Task.yield() }",
                "public static func megaYield(times: Int) async { await Task.yield() }",
                "static func quietYield() async { await Task.yield() }",
                "public static func megaYield(count: Int) async { func inner() async { await Task.yield() } }",
                "public static var yielded: Void { get async { await Task.yield() } }",
            ] {
                #expect(!Self.passes("task sleep", at: "Task.yield", in: Self.yielding(member)), "\(member)")
            }
        }

        @Test func `a raw property the upstream declares keeps its name and its type`() {
            let upstream = """
                public struct Failure {}

                extension Failure: CustomNSError {
                    public static var errorDomain: String { "fixture" }
                }
                """
            let surface = Rule.Source.Surface.upstream(of: [(path: "Source/Fixture/Failure.swift", text: upstream)])
            func passes(_ rule: Swift.String, in text: Swift.String) -> Swift.Bool {
                Rule.Source.Surface.Page(path: "Sources/Fixture/Failure.swift", text: text)
                    .passes(rule: rule, line: 2, column: 23, in: surface)
            }
            let same = "extension Failure: CustomNSError {\n    public static var errorDomain: String { \"fixture\" }\n}\n"
            let other = "extension Failure: CustomNSError {\n    public static var errorDomain: Int { 1 }\n}\n"
            #expect(passes("raw concept", in: same))
            #expect(!passes("raw concept", in: other))
            #expect(!passes("compound identifier", in: same))
        }

        @Test func `a kept part is named in the README by its path and a reason`() {
            let readme = """
                ## What differs from Box 1.0.0

                - `Sources/Other`: no kept part.

                ## What is kept from Box 1.0.0

                - `Sources/Kept/`: rule.codes has no replacement yet.
                - `Sources/One.swift`: another fork needs it.
                - `Sources/Bare`
                - `Sources/Empty`:

                ## License

                - `Sources/After`: no kept part.
                """
            let kept = Rule.Source.Surface.Kept(readme: readme)
            #expect(kept.parts.keys.sorted() == ["Sources/Kept", "Sources/One.swift"])
            #expect(kept.holds("Sources/Kept/A.swift") && kept.holds("Sources/One.swift"))
            #expect(!kept.holds("Sources/KeptMore/A.swift") && !kept.holds("Sources/One.swift.swift"))
        }

        @Test func `every finding in a kept file of a fork is left out, of any engine`() {
            var upstream = Self.upstream
            upstream.kept = ["Kept.swift"]
            let revision = Swift.String(repeating: "a", count: 40)
            let subject = Rule.Source.Subject(identity: "rule-forks/fixture@\(revision)", root: "/fixture", artifacts: [])
            for engine in ["swift-linter", "swiftlint", "swift-format"] {
                let findings = ["Kept.swift", "Own.swift"].map { file in
                    Rule.Source.Finding(
                        rule: .init(engine: .init(engine), token: "line_length"),
                        diagnostic: .init(
                            location: .init(fileID: file, filePath: "/fixture/\(file)", line: 1, column: 1),
                            severity: .error,
                            identifier: "line_length",
                            message: "long"
                        ),
                        repair: .unavailable(.init(code: "unavailable", detail: file))
                    )
                }
                let measurement = Rule.Source.Measurement(
                    engine: .init(engine),
                    subject: subject,
                    rules: .init(active: [], applicable: []),
                    files: ["/fixture/Kept.swift", "/fixture/Own.swift"],
                    verdict: .findings(findings)
                )
                let standing = Rule.Repository.Standing(kind: "fork").with(upstream: upstream)
                let passed = Rule.Source.Application(standing: standing).passing([measurement], root: "/fixture/")
                #expect(passed.flatMap(\.suppressions).map { $0.diagnostic.location.file.path?.string ?? "" } == ["/fixture/Kept.swift"])
            }
        }

        @Test func `a repository that is no fork suppresses nothing`() {
            let standing = Rule.Repository.Standing(kind: "atom").with(upstream: Self.upstream)
            let revision = Swift.String(repeating: "a", count: 40)
            let subject = Rule.Source.Subject(identity: "rule-codes/fixture@\(revision)", root: "/fixture", artifacts: [])
            let findings = ["int public parameter", "task sleep"].map { token in
                Rule.Source.Finding(
                    rule: .init(engine: .init("swift-linter"), token: token),
                    diagnostic: .init(
                        location: .init(fileID: "Fixture.swift", filePath: "/fixture/Fixture.swift", line: 1, column: 1),
                        severity: .error,
                        identifier: "int public parameter",
                        message: "a bare Int"
                    ),
                    repair: .unavailable(.init(code: "unavailable", detail: "Fixture.swift"))
                )
            }
            let measurement = Rule.Source.Measurement(
                engine: .init("swift-linter"),
                subject: subject,
                rules: .init(active: [], applicable: []),
                files: ["/fixture/Fixture.swift"],
                verdict: .findings(findings)
            )
            let passed = Rule.Source.Application(standing: standing).passing([measurement], root: "/fixture/")
            #expect(passed.flatMap(\.suppressions).isEmpty)
        }

        @Test func `a word of a vendor in a generated file is no finding, and the same word elsewhere is one`() {
            let standing = Rule.Repository.Standing(kind: "composition")
            let revision = Swift.String(repeating: "a", count: 40)
            let subject = Rule.Source.Subject(identity: "rule-codes/fixture@\(revision)", root: "/fixture", artifacts: [])
            let files = ["Sources/Shop/Generated/Shop.Types.1.swift", "Sources/Shop/Shop.swift"]
            let findings = files.map { file in
                Rule.Source.Finding(
                    rule: .init(engine: .init("swiftlint"), token: "inclusive_language"),
                    diagnostic: .init(
                        location: .init(fileID: file, filePath: "/fixture/\(file)", line: 1, column: 1),
                        severity: .warning,
                        identifier: "inclusive_language",
                        message: "a word"
                    ),
                    repair: .unavailable(.init(code: "unavailable", detail: file))
                )
            }
            let measurement = Rule.Source.Measurement(
                engine: .init("swiftlint"),
                subject: subject,
                rules: .init(active: [], applicable: []),
                files: files.map { "/fixture/\($0)" },
                verdict: .findings(findings)
            )
            let passed = Rule.Source.Application(standing: standing).passing([measurement], root: "/fixture/")
            #expect(passed.flatMap(\.suppressions).map { $0.diagnostic.location.file.path?.string ?? "" } == ["/fixture/\(files[0])"])
        }

        @Test func `a shorthand that would name another type is recognised`() {
            let text = """
                let other = MemoryLayout<Array::Array<Int>>.stride
                let library = MemoryLayout<Swift::Array<Int>>.stride
                let plain: Array<Int> = []
                """
            let page = Rule.Source.Surface.Page(path: "Tests/Fixture Tests/Fixture Tests.swift", text: text)
            #expect(page.namesakes(line: 1, column: 26))
            #expect(!page.namesakes(line: 2, column: 28))
            #expect(!page.namesakes(line: 3, column: 12))
        }
    }
#endif
