public import Async_Fanout
internal import Kernel_System

extension Async.Fanout {
    public static var processors: Swift.Int {
        Swift.Int(CPU.Logical.count)
    }

    public init(jobs: Swift.Int? = nil) {
        self.init(jobs: Cardinal(UInt(clamping: jobs ?? Self.processors)))
    }
}
