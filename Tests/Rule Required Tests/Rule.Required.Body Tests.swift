#if Command
    import NIST_FIPS_180_4
    import Rule
    import Rule_Required
    import Testing

    @Suite struct `Rule.Required.Body Tests` {
        static func digests(_ text: Swift.String) -> [Swift.String?] {
            Rule.Required.spans(in: text).map { $0.body?.digest.hex }
        }

        static let written = """
            @Test func `a word is found`() {
                let found = Words(["one", "two"]).find("two")
                #expect(found == 1)
            }
            """

        @Test func `the same body in two packages gives the same hash, under any name`() throws {
            let first = try #require(Self.digests(Self.written).first)
            let second = Self.digests(Self.written.replacing("a word is found", with: "the second word"))
            #expect(first != nil)
            #expect(second == [first])
        }

        @Test func `layout, a comment and a trailing comma keep the hash`() {
            let laid = """
                @Test
                func `a word is found`() {
                    // the second word
                    let found = Words([
                        "one",
                        "two",
                    ]).find("two")

                    #expect(found == 1)
                }
                """
            #expect(Self.digests(laid) == Self.digests(Self.written))
        }

        @Test func `another expected value changes the hash`() {
            #expect(Self.digests(Self.written.replacing("== 1", with: "== 2")) != Self.digests(Self.written))
        }

        @Test func `a body under 40 characters, and one of a helper, has none`() {
            let short = "@Test func `one`() { #expect(f() == 1) }"
            let helper = Self.written.replacing("@Test ", with: "")
            #expect(Self.digests(short) == [nil])
            #expect(Self.digests(helper) == [nil])
        }
    }
#endif
