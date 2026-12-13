public import Async_Fanout
internal import Kernel_System

extension Async.Fanout {
    public static var processors: Cardinal {
        CPU.Logical.count.underlying
    }

    public init() {
        self.init(jobs: Self.processors)
    }
}
