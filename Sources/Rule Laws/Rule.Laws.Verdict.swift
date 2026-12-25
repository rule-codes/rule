#if Command
    internal import Product_Macro
    package import Rule

    extension Rule.Laws {
        @Memberwise
        package struct Verdict: Sendable, Hashable {
            package let state: State
            package let lawless: [Subject]
            package let unrun: [Function]
            package let absent: [Function]
        }
    }

    extension Rule.Laws.Verdict {
        package init(_ laws: Rule.Laws, absent: Swift.Set<Swift.String> = [], executed: (Rule.Laws.Function) -> Swift.Bool) {
            guard !laws.protocols.isEmpty else {
                self.init(state: .empty, lawless: [], unrun: [], absent: [])
                return
            }
            let covered = Swift.Set(laws.functions.flatMap(\.protocols))
            let lawless = laws.protocols.filter { !covered.contains($0.name) }
            let idle = laws.functions.filter { !executed($0) }
            let unrun = idle.filter { !absent.contains($0.name) }
            self.init(
                state: lawless.isEmpty && unrun.isEmpty ? .green : .red,
                lawless: lawless,
                unrun: unrun,
                absent: idle.filter { absent.contains($0.name) }
            )
        }
    }
#endif
