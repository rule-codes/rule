import Async_Fanout
import Rule_Model
import Testing

enum `Async.Fanout Tests` {}

extension `Async.Fanout Tests` {
    @Suite struct Test {
        @Suite struct Unit {}
    }
}

extension `Async.Fanout Tests`.Test.Unit {
    @Test
    func `A stated bound is taken`() {
        let asked: Swift::Int? = 3
        #expect(Async.Fanout(jobs: asked).jobs == 3)
    }

    @Test
    func `An unstated bound is the processor count`() {
        #expect(Async.Fanout().jobs == Cardinal(UInt(clamping: Async.Fanout.processors)))
    }
}
