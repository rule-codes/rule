#if Command
    import Rule
    import Rule_Reason
    import Testing

    @Suite struct `Rule.Reason Tests` {
        static let place = Rule.Reason.Place(["A.swift", "", "f"], code: ["a + 1"])

        static func reason(_ place: Rule.Reason.Place = Self.place, writer: Swift.Int = 1, reader: Swift.Int?) throws -> Rule.Reason {
            .init(place: place, claim: .safe, text: "bounded", writer: try #require(.init(writer)), reader: reader.flatMap(Rule.Reason.Job.init))
        }

        @Test func `a reason that another job read counts`() throws {
            let judged = Rule.Reason.Judged([try Self.reason(reader: 2)], at: [Self.place])
            #expect(judged.fault(at: Self.place) == nil)
            #expect(judged.said(at: Self.place) == "safe: bounded")
            #expect(judged.summary == "reasons that count: 1; that do not: 0")
        }

        @Test func `a reason without a reader does not count`() throws {
            let judged = Rule.Reason.Judged([try Self.reason(reader: nil)], at: [Self.place])
            #expect(judged.reason(at: Self.place) == nil)
            #expect(judged.fault(at: Self.place) == .unread)
        }

        @Test func `a reason that its own writer read does not count`() throws {
            let judged = Rule.Reason.Judged([try Self.reason(writer: 2, reader: 2)], at: [Self.place])
            #expect(judged.reason(at: Self.place) == nil)
            #expect(judged.fault(at: Self.place) == .own)
        }

        @Test func `a reason whose code changed does not count, and its place says so`() throws {
            let changed = Rule.Reason.Place(["A.swift", "f"], code: ["a + 2"])
            let judged = Rule.Reason.Judged([try Self.reason(reader: 2)], at: [changed])
            #expect(changed.name == Self.place.name)
            #expect(judged.reason(at: changed) == nil)
            #expect(judged.fault(at: changed) == .changed)
            #expect(judged.summary == "reasons that count: 0; that do not: 1 (1: its code changed or is gone)")
        }

        @Test func `a reason speaks of its own place only`() throws {
            let elsewhere = Rule.Reason.Place(["B.swift", "f"], code: ["a + 1"])
            let twin = Rule.Reason.Place(["A.swift", "f"], code: ["b + 1"])
            let judged = Rule.Reason.Judged([try Self.reason(reader: 2)], at: [Self.place, elsewhere, twin])
            #expect(judged.said(at: elsewhere) == "no reason")
            #expect(judged.said(at: twin) == "no reason")
        }

        @Test func `a reason is read with its place, digest, claim, text, writer and reader`() throws {
            let read = try Rule.Reason.list(
                parsing: #"[{"place": "A.swift f", "digest": "ab", "claim": "lock", "reason": "one lock", "writer": 1, "reader": 2}]"#
            )
            let place = Rule.Reason.Place(name: "A.swift f", digest: "ab")
            #expect(read == [.init(place: place, claim: .lock, text: "one lock", writer: try #require(.init(1)), reader: .init(2))])
        }

        @Test(arguments: [
            #"{"digest": "ab", "claim": "lock", "reason": "r", "writer": 1}"#,
            #"{"place": "p", "claim": "lock", "reason": "r", "writer": 1}"#,
            #"{"place": "p", "digest": "ab", "claim": "trust me", "reason": "r", "writer": 1}"#,
            #"{"place": "p", "digest": "ab", "claim": "lock", "reason": " ", "writer": 1}"#,
            #"{"place": "p", "digest": "ab", "claim": "lock", "reason": "r"}"#,
            #"{"place": "p", "digest": "ab", "claim": "lock", "reason": "r", "writer": 0}"#,
            #"{"place": "p", "digest": "ab", "claim": "lock", "reason": "r", "writer": 1, "reader": "me"}"#,
        ]) func `an entry that misses a part or names no job is refused`(_ entry: Swift.String) {
            #expect(throws: Rule.Error.self) { try Rule.Reason.list(parsing: "[\(entry)]") }
        }

        @Test func `each claim belongs to one command`() {
            let all = [Rule.Reason.Claim.traps, Rule.Reason.Claim.waivers, Rule.Reason.Claim.breaks]
            #expect(all.reduce(0) { $0 + $1.count } == Rule.Reason.Claim.allCases.count)
            #expect(Swift.Set(all.joined()) == Swift.Set(Rule.Reason.Claim.allCases))
        }
    }
#endif
