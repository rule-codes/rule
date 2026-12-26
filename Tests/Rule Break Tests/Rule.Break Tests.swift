#if Command
    import Git
    import Rule
    import Rule_Break
    import Rule_Coverage
    import Testing

    @Suite struct `Rule.Break Tests` {
        static let text = """
            struct Side: Hashable {
                var value: Int
                func hash(into hasher: inout Hasher) {
                    hasher.combine(value)
                    hasher.combine(1)
                }
                func isLong(_ other: Int) -> Bool {
                    guard other > 10 && value == 2 else { return false }
                    log(other)
                    return check(other)
                }
                var half: Int { value / 2 }
                mutating func grow() { step(); if ready() { step() } }
                init?(_ text: String) { guard text.isEmpty else { return nil }; value = 0 }
            }
            """

        static func breaks(_ text: Swift.String) -> [Rule.Break] { Rule.Break.Source(text, file: "Side.swift").breaks }

        static func lines(_ breaks: [Rule.Break]) -> [Swift.Int] {
            breaks.filter { $0.kind != .body }.map(\.position.line).reduce(into: []) { if $0.last != $1 { $0.append($1) } }
        }

        static func region(_ first: Swift.Int, _ last: Swift.Int, _ count: Swift.Int) -> Rule.Coverage.Region {
            .init(file: "Side.swift", start: .init(line: first, column: 1), end: .init(line: last, column: 200), count: count)
        }

        @Test func `one break per line is chosen, and no call is deleted inside hash(into:)`() {
            let small = Self.breaks(Self.text).filter { $0.kind != .body }
            let chosen = Rule.Break.chosen(small, in: [Self.region(1, 15, 1)])
            #expect(
                chosen.map { "\($0.position.line) \($0.change)" } == [
                    "8 `other > 10`: > became >=",
                    "9 `log(other)` deleted",
                    "10 `return check(other)` returned false",
                    "12 `value / 2` returned 0",
                    "13 `ready()` negated",
                    "14 `text.isEmpty` negated",
                ]
            )
        }

        @Test func `code that no test ran is not broken`() {
            let small = Self.breaks(Self.text).filter { $0.kind != .body }
            let chosen = Rule.Break.chosen(small, in: [Self.region(1, 15, 1), Self.region(8, 12, 0)])
            #expect(chosen.map(\.position.line) == [13, 14])
        }

        @Test func `whole bodies return a default or at once`() {
            let bodies = Self.breaks(Self.text).filter { $0.kind == .body }
            #expect(bodies.map(\.position.line) == [7, 12, 13, 14])
            #expect(
                bodies.map(\.change) == [
                    "the whole body returned false", "the whole body returned 0", "the whole body deleted", "the whole body returned nil",
                ]
            )
        }

        @Test func `each break is written behind its number, and the lines stay where they are`() {
            let source = Rule.Break.Source(Self.text, file: "Side.swift")
            let chosen = Rule.Break.chosen(source.breaks.filter { $0.kind != .body }, in: [Self.region(1, 15, 1)])
            let written = source.written(Swift.Dictionary(uniqueKeysWithValues: chosen.enumerated().map { ($0.offset, $0.element) }))
            let lines = written.split(separator: "\n", omittingEmptySubsequences: false).map { $0.drop { $0 == " " } }
            #expect(lines.count == 15)
            #expect(lines[7] == "guard (__ruleBreak(0) ? other >= 10 : other > 10) && value == 2 else { return false }")
            #expect(lines[8] == "if !__ruleBreak(1) { log(other) }")
            #expect(lines[9] == "if __ruleBreak(2) { return false }; return check(other)")
            #expect(lines[11] == "var half: Int { if __ruleBreak(3) { return 0 }; return value / 2 }")
            #expect(lines[12] == "mutating func grow() { step(); if __ruleBreak(4, ready()) { step() } }")
            #expect(source.written([:]) == Self.text)
        }

        @Test func `a break inside the value of another is written in it`() {
            let text = """
                func all(_ values: [Int]) -> [Int] {
                    return values.filter {
                        $0 != 3
                    }
                }
                """
            let source = Rule.Break.Source(text, file: "Side.swift")
            let chosen = Rule.Break.chosen(source.breaks.filter { $0.kind != .body }, in: [Self.region(1, 5, 1)])
            let written = source.written([4: chosen[0], 5: chosen[1]])
            #expect(
                written == """
                    func all(_ values: [Int]) -> [Int] {
                        if __ruleBreak(4) { return [] }; return values.filter {
                            (__ruleBreak(5) ? $0 == 3 : $0 != 3)
                        }
                    }
                    """
            )
        }

        @Test func `the condition of a conditional block and a macro are left alone`() {
            let text = """
                func plain() {
                    #if swift(>=6) && FAST
                        #expect(1 == 2)
                        run()
                        walk()
                    #endif
                }
                """
            #expect(Self.breaks(text).filter { $0.kind != .body }.map(\.change) == ["`run()` deleted", "`walk()` deleted"])
        }

        @Test func `a break that changes nothing, or only the speed, is not made`() {
            let text = """
                extension Side {
                    init?(checked: Int) { log(); guard checked.isEmpty else {
                        return nil }
                        values.reserveCapacity(checked)
                        assert(checked > 3)
                        self.init()
                        Swift::precondition(isRight(checked), "wrong") }
                    var isFree: Bool { false }
                }
                """
            #expect(
                Self.breaks(text).filter { $0.kind != .body }.map(\.change) == [
                    "`log()` deleted", "`checked.isEmpty` negated", "`Swift::precondition(isRight(checked), \"wrong\")` deleted", "`false` returned true",
                ]
            )
        }

        @Test func `an error of the compiler refuses the break that holds its line, or the nearest before it`() {
            let chosen = Rule.Break.chosen(Self.breaks(Self.text).filter { $0.kind != .body }, in: [Self.region(1, 15, 1)])
            let numbered = Swift.Dictionary(uniqueKeysWithValues: chosen.enumerated().map { ($0.offset, $0.element) })
            let output = """
                /c/Side.swift:9:3: error: call can throw
                /c/Side.swift:11:1: \u{1B}[1;31merror: \u{1B}[1;39mmissing return\u{1B}[0;0m
                /c/Side.swift:13:1: warning: unused
                /c/Other.swift:12:1: error: elsewhere
                /elsewhere/Side.swift:14:1: error: elsewhere
                """
            #expect(Rule.Break.refused(output, root: "/c", breaks: numbered) == [1, 2])
        }

        @Test func `only a public or open declaration is marked public`() {
            let text = """
                public struct Box {
                    public func a() { one() }
                    func b() { one() }
                    public private(set) var c: Int { one(); return 1 }
                }
                public extension Box {
                    func d() { one() }
                    private func e() { one() }
                }
                extension Box {
                    func f() { one() }
                    public func g() { func h() { one() } }
                }
                """
            let lines = Self.breaks(text).filter { $0.kind == .call && $0.isPublic }.map(\.position.line)
            #expect(lines == [2, 4, 7, 12])
        }

        @Test func `a break is bound to the code of its declaration, not to its place or its comments`() {
            let first = Self.breaks("func a() {\n    one()\n}\nfunc b() {\n    one()\n}")
            let moved = Self.breaks("\n\nfunc a() {\n    // said\n    one()\n}")
            let changed = Self.breaks("func a() {\n    one()\n    two()\n}")
            #expect(first[0].place == moved[0].place)
            #expect(first[0].place != first[1].place)
            #expect(first[0].place != changed[0].place)
            #expect(Self.breaks("func a() { one(); one() }").map(\.place).count == Swift.Set(Self.breaks("func a() { one(); one() }").map(\.place)).count)
        }

        @Test func `the lines of a change are those the diff adds, and every line of a new file`() {
            let diff = """
                diff --git a/Sources/A.swift b/Sources/A.swift
                --- a/Sources/A.swift
                +++ b/Sources/A.swift
                @@ -2 +2 @@ func a() {
                -    old()
                +    new()
                @@ -7,2 +7,0 @@
                @@ -9,0 +8,2 @@
                +++ b/Sources/A B.swift\t
                @@ -1 +1 @@
                """
            let changes = Rule.Break.Changes(diff: diff, untracked: ["Sources/New.swift"])
            #expect(changes.lines == ["Sources/A.swift": [2, 8, 9], "Sources/A B.swift": [1]])
            #expect(changes.holds("Sources/A.swift", 1, through: 2))
            #expect(!changes.holds("Sources/A.swift", 3, through: 7))
            #expect(changes.holds("Sources/New.swift", 40, through: 40))
        }

        @Test func `what a release build drops, a text for people and a call for speed are not broken`() {
            let text = """
                struct Box: CustomStringConvertible {
                    var description: String { if long { return "a" }; return "b" }
                    func a() {
                        #if DEBUG
                            one()
                        #else
                            two()
                        #endif
                        values.reserve(minimum: n > 0 ? n : 0)
                        values.reserveCapacity(count { $0 > 1 })
                    }
                }
                """
            #expect(Self.breaks(text).filter { $0.kind != .body }.map(\.change) == ["`two()` deleted"])
        }

        @Test func `a value that only feeds reserveCapacity is not broken, and one that is read elsewhere or shared is`() {
            let text = """
                struct Box {
                    static var room: Int { 192 }
                    static var used: Int { 64 }
                    public static var shown: Int { 32 }
                    var size: Int { 16 }
                    func a(_ n: Int) -> String {
                        let extra = n == 3 ? 1 : 2
                        let kept = n == 4 ? 1 : 2
                        text.reserveCapacity(Self.room + Self.used + Self.shown + extra + kept + size)
                        text.append(kept + Self.used)
                        return text
                    }
                }
                """
            #expect(Self.lines(Self.breaks(text)) == [3, 4, 8, 10, 11])
            let other = Rule.Break.Uses([text, "func b(_ box: Box) { if let size { log(Box.room) } }"])
            #expect(Self.lines(Rule.Break.Source(text, file: "Side.swift", uses: other).breaks) == [2, 3, 4, 5, 8, 10, 11])
        }

        @Test func `an order is shifted only in a guard or a precondition, and against zero only in a precondition`() {
            let text = """
                func a(_ x: Int, _ y: Int, _ byte: UInt8, _ front: Bool) -> Bool {
                    if x > y { go() }
                    while x < y { go() }
                    guard x > 0, byte < 0x80 else { return false }
                    guard x < y else { return false }
                    precondition(x > 0, front == true ? "a" : "b")
                    fatalError(front == true ? "a" : "b")
                    return x < y
                }
                """
            #expect(Self.breaks(text).filter { $0.kind == .comparison }.map(\.position.line) == [5, 6])
        }

        @Test func `code this platform does not compile is not broken, and code under a condition it cannot decide is`() {
            let text = """
                func a() {
                    #if os(Windows)
                        windows()
                    #elseif canImport(Darwin) || targetEnvironment(simulator)
                        apple()
                    #elseif swift(>=9) && !os(Linux)
                        later()
                    #elseif swift(>=6) || os(macOS)
                        now()
                    #elseif canImport(Musl)
                        musl()
                    #elseif os(Linux) && FAST
                        fast()
                    #elseif !(os(Windows) || false)
                        linux()
                    #elseif FAST
                        never()
                    #else
                        nowhere()
                    #endif
                    #if arch(arm64)
                        arm()
                    #else
                        intel()
                    #endif
                }
                """
            let breaks = Rule.Break.Source(text, file: "Side.swift", platform: .init(system: "Linux", architecture: "x86_64")).breaks
            #expect(breaks.filter { $0.kind != .body }.map(\.change) == ["now", "musl", "fast", "linux", "intel"].map { "`\($0)()` deleted" })
        }

        @Test func `a call in a helper only hash(into:) reaches is not deleted, and one in a helper anything else calls is`() {
            let text = """
                struct Side: Hashable {
                    func hash(into hasher: inout Hasher) { nested(into: &hasher); mixed(into: &hasher); open(into: &hasher) }
                    func nested(into hasher: inout Hasher) { one(); deeper(&hasher) }
                    private func deeper(_ hasher: inout Swift.Hasher) { two(); if more { nested(into: &hasher) } }
                    func mixed(into hasher: inout Hasher) { three() }
                    public func open(into hasher: inout Hasher) { four() }
                    func unused(into hasher: inout Hasher) { five() }
                    func plain() { six() }
                    var digest: Int { var hasher = Hasher(); mixed(into: &hasher); return hasher.finalize() }
                }
                """
            func calls(_ uses: Rule.Break.Uses) -> [Swift.String] {
                Rule.Break.Source(text, file: "Side.swift", uses: uses).breaks.filter { $0.kind == .call }.map(\.change)
            }
            let kept = ["three", "four", "five", "six"].map { "`\($0)()` deleted" }
            #expect(calls(.init([text])) == kept + ["`mixed(into: &hasher)` deleted"])
            #expect(!Self.breaks(text).contains { $0.kind == .body && $0.position.line < 5 })
            let tested = calls(.init([text, "@Test func a() { side.nested(into: &hasher) }"]))
            #expect(tested == ["`one()` deleted", "`deeper(&hasher)` deleted", "`two()` deleted", "`nested(into: &hasher)` deleted"] + kept + ["`mixed(into: &hasher)` deleted"])
        }

        @Test func `a value read only for the debugDescription of an error is not broken, and one that is also read elsewhere is`() {
            let text = """
                struct Decoder {
                    var kind: String { value == nil ? "nothing" : "a value" }
                    var place: String { path.isEmpty ? "the top" : "inside" }
                    public var shown: String { "shown" }
                    func fail() -> DecodingError {
                        .dataCorrupted(.init(codingPath: path, debugDescription: "found \\(kind) at \\(place), \\(shown)"))
                    }
                    func isTop() -> Bool { place == "the top" }
                }
                """
            #expect(Self.lines(Self.breaks(text)) == [3, 4, 8])
        }

        @Test func `an estimate of zero is always right, and any other change of an estimate is made`() {
            let text = """
                struct Box: Sequence {
                    var underestimatedCount: Int { values.count }
                    var count: Int { values.count }
                }
                struct Two: Sequence {
                    var underestimatedCount: Int { if a == 1 { return a }; return 0 }
                }
                """
            #expect(
                Self.breaks(text).map { "\($0.position.line) \($0.change)" } == [
                    "3 `values.count` returned 0", "3 the whole body returned 0", "6 `a == 1` negated", "6 `a == 1`: == became !=", "6 `return 0` returned 1",
                ]
            )
        }

        @Test func `a file whose every statement stands behind another platform compiles to nothing`() {
            let linux = Rule.Break.Platform()
            for condition in ["os(Windows)", "Glob && os(Windows)", "canImport(WinSDK)", "os(Windows) || os(macOS)"] {
                #expect(!linux.compiles("// a note\n#if \(condition)\n    import Testing\n#endif\n"), "\(condition)")
            }
            for condition in ["Glob", "os(Linux)", "!os(Windows)", "os(Windows) || Glob"] {
                #expect(linux.compiles("#if \(condition)\n    import Testing\n#endif\n"), "\(condition)")
            }
            #expect(linux.compiles("import Testing\n#if os(Windows)\n    let a = 1\n#endif\n"))
            #expect(linux.compiles("#if os(Windows)\n    let a = 1\n#else\n    let a = 2\n#endif\n"))
            #expect(Rule.Break.Platform(system: "Windows").compiles("#if os(Windows)\n    let a = 1\n#endif\n"))
        }

        @Test func `a private value that only feeds reserveCapacity and otherwise reads only itself is not broken, and one read elsewhere or not private is`() {
            func text(_ modifier: Swift.String, _ more: Swift.String = "") -> Swift.String {
                """
                struct Node {
                    func all() { list.reserveCapacity(leaves) }
                    \(modifier)var leaves: Int { nodes.reduce(0) { $0 + $1.leaves } }
                    \(more)
                }
                """
            }
            #expect(Self.lines(Self.breaks(text("private "))) == [])
            #expect(Self.lines(Self.breaks(text(""))) == [3])
            #expect(Self.lines(Self.breaks(text("private ", "func isBig() -> Bool { leaves == 9 }"))) == [3, 4])
        }

        @Test func `a private value read only for a text that a private function puts in a debugDescription is not broken, and the nearest others are`() {
            func text(_ body: Swift.String, _ modifier: Swift.String = "private ") -> Swift.String {
                """
                extension Decoder {
                    \(modifier)func context(_ text: String, _ path: Path) -> Context { \(body) }
                    private var found: String { value == nil ? "nothing" : "a value" }
                    func fail() -> Failure { .init(context("found \\(found)", path)) }
                }
                """
            }
            let told = ".init(codingPath: path, debugDescription: \"\\(text) here\")"
            #expect(Self.lines(Self.breaks(text(told))) == [])
            #expect(Self.lines(Self.breaks(text(told, ""))) == [3])
            #expect(Self.lines(Self.breaks(text(".init(codingPath: [text], debugDescription: text)"))) == [3])
            #expect(Self.lines(Self.breaks(text(told) + "\nfunc place(_ context: (String, Path) -> Int) {}")) == [3])
            let elsewhere = "struct Other { func isFound() -> Bool { found == \"x\" }; let found: String }"
            #expect(Self.lines(Rule.Break.Source(text(told), file: "Side.swift", uses: .init([text(told), elsewhere])).breaks) == [])
        }

        static let ledger = """
            struct Ledger {
                let end: Int
                var marks: Swift::Span<Int> {
                    get {
                        let span = unsafe Swift::Span(_unsafeStart: base, count: end)
                        return unsafe _overrideLifetime(span, borrowing: self)
                    }
                }
                let names: [String]
                let raw: UnsafePointer<Int>
                func isTaken(_ place: Int) -> Bool { marks[place] & 1 == 1 }
                func isRaw(_ place: Int) -> Bool { raw[place] == 1 }
                func isLate(_ place: Int) -> Bool { place > 3 && marks[place] == 1 }
            """

        static func shifts(_ line: Swift.String) -> Swift.Int {
            breaks("\(ledger)\n    func a(_ i: Int) { \(line) }\n}").count { found in
                found.kind == .comparison && found.position.line == 14 && ["end", "limit", "count"].contains { found.change.contains($0) }
            }
        }

        @Test func `a bound in a precondition is not shifted where the next condition reads past the end and traps`() {
            for line in [
                "precondition(i < end && isTaken(i))", "precondition(end > i && !isTaken(i))", "precondition(i < end && isBig && marks[i] > 1)",
                "Swift::precondition((i < end) && isTaken(i))", "precondition(i < names.count && names[i] == name)",
            ] {
                #expect(Self.shifts(line) == 0, "\(line)")
            }
        }

        @Test func `a bound is shifted where the next condition may not trap, reads another place, or is not reached, and where false is an answer`() {
            for line in [
                "precondition(i < end && isRaw(i))", "precondition(i < end && isLate(i))", "precondition(i < end && isTaken(j))",
                "precondition(isTaken(i) && i < end)", "precondition(i < end || isTaken(i))", "precondition(i < limit && isTaken(i))",
                "guard i < end && isTaken(i) else { return }",
            ] {
                #expect(Self.shifts(line) == 1, "\(line)")
            }
            let two = "\(Self.ledger)\n    func a(_ i: Int) { precondition(i < end && isTaken(i)) }\n}\nstruct Other { let end = 2 }"
            #expect(Self.breaks(two).contains { $0.kind == .comparison && $0.position.line == 14 })
        }

        @Test func `the copy does not turn warnings into errors`() {
            #expect(Rule.Break.Switch.manifest("[.a, .treatAllWarnings(as: .error),]") == "[.a, ]")
        }
    }
#endif
