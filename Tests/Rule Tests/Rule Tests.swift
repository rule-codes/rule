import Rule
import Testing

@Suite
struct `Rule Tests` {
    static func rule(
        _ check: Rule.Check,
        basis: Rule.Basis = .judgement(nil),
        reason: String? = "A long one is not read.",
        fix: String? = "cut it"
    ) -> Rule {
        Rule(
            "short name",
            statement: "A name is short.",
            reason: reason,
            basis: basis,
            fix: fix,
            check: check
        )
    }

    @Test
    func `the message is the id, the statement, the reason and the fix`() {
        let rule = Self.rule(.detector(sees: "a `let`", repair: .cheap))
        #expect(rule.message() == "[short name]: A name is short. A long one is not read. Fix: cut it")
    }

    @Test
    func `the message begins with what was found and ends with the fix of that finding`() {
        let rule = Self.rule(.detector(sees: "a `let`", repair: .cheap), basis: .judgement("N1"))
        #expect(
            rule.message("`abcdef` is long.", fix: "write `a`")
                == "[short name] [N1]: `abcdef` is long. A name is short. A long one is not read. Fix: write `a`"
        )
    }

    @Test
    func `what holds only for this place stands between the reason and the fix`() {
        let rule = Self.rule(.detector(sees: "a `let`", repair: .cheap))
        #expect(
            rule.message(here: "`abcdef` has six letters.")
                == "[short name]: A name is short. A long one is not read. `abcdef` has six letters. Fix: cut it"
        )
    }

    @Test
    func `a rule that states no reason or no fix leaves them out of the message`() {
        let rule = Self.rule(.detector(sees: "a `let`", repair: .cheap), reason: nil, fix: nil)
        #expect(rule.message() == "[short name]: A name is short.")
        #expect(rule.message(fix: "write `a`") == "[short name]: A name is short. Fix: write `a`")
    }

    @Test(arguments: [Rule.Basis.judgement(nil), .test("a long name"), .link("https://swift.org"), .unstated])
    func `only a citation is part of the message`(basis: Rule.Basis) {
        let check = Rule.Check.detector(sees: "a `let`", repair: .cheap)
        #expect(Self.rule(check, basis: basis).message() == Self.rule(check).message())
    }

    @Test
    func `a case has its own text and citations, and its gaps are filled`() {
        let rule = Rule(
            "short name",
            statement: "A name is short.",
            reason: nil,
            basis: .judgement("N1"),
            fix: nil,
            cases: [
                .init("long", "`‹name›` has ‹count› letters; `<T> { }` stays."),
                .init("acronym", citing: ["N1", "N2"], "`‹name›` is an acronym."),
                .init("bare", citing: [], "no name."),
            ],
            check: .detector(sees: "a `let`", repair: .cheap)
        )
        #expect(rule.message(case: "long", ["name": "abcdef", "count": "6"]) == "[short name] [N1]: `abcdef` has 6 letters; `<T> { }` stays.")
        #expect(rule.message(case: "acronym", ["name": "‹x›"]) == "[short name] [N1] [N2]: `‹x›` is an acronym.")
        #expect(rule.message(case: "bare") == "[short name]: no name.")
        #expect(rule.message(case: "long", ["name": "abcdef"]) == "[short name] [N1]: `abcdef` has ‹count› letters; `<T> { }` stays.")
        #expect(rule.message(case: "unknown") == rule.message())
    }

    @Test
    func `a mark without its pair is no gap`() {
        func text(_ text: String) -> String { Rule.Case("case", text).text(["a": "1", "": "0"]) }
        #expect(text("").isEmpty)
        #expect(text("› ‹a› ›") == "› 1 ›")
        #expect(text("‹a›‹a") == "1‹a")
        #expect(text("‹a›‹") == "1‹")
        #expect(text("‹›‹a›") == "01")
        #expect(text("‹b ‹a›") == "‹b ‹a›")
    }

    @Test
    func `a rule is shown before the work when nothing checks it or its repair is expensive`() {
        #expect(Self.rule(.none(why: "taste")).isShownBefore)
        #expect(Self.rule(.wanted(issue: "rule-codes/Issues#372")).isShownBefore)
        #expect(Self.rule(.detector(sees: "a `let`", repair: .expensive(why: "rows are written"))).isShownBefore)
        #expect(!Self.rule(.detector(sees: "a `let`", repair: .cheap)).isShownBefore)
    }

    @Test
    func `only a detector says what it sees`() {
        #expect(Rule.Check.detector(sees: "a `let`", repair: .cheap).sees == "a `let`")
        #expect(Rule.Check.none(why: "taste").sees == nil)
        #expect(Rule.Check.wanted(issue: "rule-codes/Issues#372").sees == nil)
    }
}
