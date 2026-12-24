#if Command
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
                    if other > 10 && value == 2 { return false }
                    log(other)
                    return check(other)
                }
                var half: Int { value / 2 }
                mutating func grow() { step(); if ready() { step() } }
                init?(_ text: String) { guard text.isEmpty else { return nil }; value = 0 }
            }
            """

        static func breaks(_ text: Swift.String) -> [Rule.Break] { Rule.Break.Source(text, file: "Side.swift").breaks }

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
            #expect(lines[7] == "if (__ruleBreak(0) ? other >= 10 : other > 10) && value == 2 { return false }")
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
                        $0 < 3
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
                            (__ruleBreak(5) ? $0 <= 3 : $0 < 3)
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
            #expect(first[0].bound == moved[0].bound)
            #expect(first[0].bound != first[1].bound)
            #expect(first[0].bound != changed[0].bound)
            #expect(Self.breaks("func a() { one(); one() }").map(\.bound).count == Swift.Set(Self.breaks("func a() { one(); one() }").map(\.bound)).count)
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

        @Test func `a recorded reason is a key, a tab and the reason`() {
            #expect(Rule.Break.Reasons("# why\nabc\tonly the speed\nbad line\n").given == ["abc": "only the speed"])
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

        @Test func `a shifted order that cannot change the result is not made`() {
            let text = """
                func a(_ x: Int, _ y: Int, _ byte: UInt8, _ all: [Int]) {
                    _ = x < y ? x : y
                    _ = all.sorted { $0 < $1 }
                    _ = byte < 0x80
                    _ = x < y
                }
                """
            #expect(Self.breaks(text).filter { $0.kind == .comparison }.map(\.position.line) == [5])
        }

        @Test func `a loop bound, an order against zero and the message of a trap are left, and a precondition is not`() {
            let text = """
                func a(_ count: Int, _ end: Int, _ front: Bool) {
                    var slot = 0
                    while slot < end { slot += 1 }
                    if count > 0 { go() }
                    precondition(count > 0, front == true ? "a" : "b")
                    fatalError(front == true ? "a" : "b")
                }
                """
            #expect(Self.breaks(text).filter { $0.kind == .comparison }.map(\.position.line) == [5])
        }

        @Test func `the copy does not turn warnings into errors`() {
            #expect(Rule.Break.Switch.manifest("[.a, .treatAllWarnings(as: .error),]") == "[.a, ]")
        }
    }
#endif
