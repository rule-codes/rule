#if Command
    import Rule
    import Rule_Required
    import Testing

    @Suite struct `Rule.Required.Span Tests` {
        @Test func `a test's span holds its arguments and says whether it expects, refuses and compares`() {
            let spans = Rule.Required.spans(
                in: """
                    @Suite struct `A Tests` {
                        @Test(arguments: [
                            (1, nil)
                        ]) func `one`(a: Int, b: Int?) { #expect(f(a) == b) }
                        @Test func `two`() { #expect(g() == "whole") }
                        func helper() {}
                    }
                    """
            )
            #expect(spans.map(\.name) == ["A Tests", "one", "two", "helper"])
            #expect(spans.map(\.role) == [.suite, .test, .test, .helper])
            #expect(spans[1].lines == 2...4)
            #expect(spans.map(\.expects) == [true, true, true, false])
            #expect(spans.map(\.refuses) == [true, true, false, false])
            #expect(spans.map(\.compares) == [true, false, true, false])
        }
    }
#endif
