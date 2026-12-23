#if Command
    import Rule
    import Testing

    @testable import Rule_CI_Validation

    extension Rule.CI.Validation.Readme {
        @Suite struct Prefix {
            @Suite struct Unit {}
        }
    }

    extension Rule.CI.Validation.Readme.Prefix.Unit {
        @Test func `a prefix counts code points, not bytes`() {
            #expect(Rule.CI.Validation.Readme.prefix("héllo wörld", 7) == "héllo w")
            #expect(Rule.CI.Validation.Readme.prefix("日本語テキスト", 3) == "日本語")
            #expect(Rule.CI.Validation.Readme.prefix("ab", 5) == "ab")
            #expect(Rule.CI.Validation.Readme.prefix("e\u{301}x", 1) == "e")
        }
    }
#endif
