#if Command
    import Async_Fanout
    import Rule
    import Testing

    enum `Async.Fanout Tests` {}

    extension `Async.Fanout Tests` {
        @Suite struct Test {
            @Suite struct Unit {}
        }
    }

    extension `Async.Fanout Tests`.Test.Unit {
        @Test
        func `An unstated bound is the processor count`() {
            #expect(Async.Fanout().jobs == Async.Fanout.processors)
        }
    }
#endif
