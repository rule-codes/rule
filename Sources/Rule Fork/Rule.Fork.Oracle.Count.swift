#if Command
    internal import Rule
    import Rule_Sweep

    extension Rule.Fork.Oracle {
        package struct Count: Swift.Sendable, Swift.Equatable {
            package var upstream: Swift.Int
            package var own: Swift.Int

            init(upstream: Swift.Int = 0, own: Swift.Int = 0) {
                self.upstream = upstream
                self.own = own
            }

            package init(reports: [Swift.String], upstream targets: [Swift.String]) {
                let modules = Swift.Set(targets.map(Self.module(of:)))
                self.init()
                for (name, module) in Rule.Sweep.XUnit(reports: reports).modules {
                    if modules.contains(name) {
                        upstream += module.tests
                    } else {
                        own += module.tests
                    }
                }
            }
        }
    }

    extension Rule.Fork.Oracle.Count {
        static func module(of target: Swift.String) -> Swift.String {
            let name = Swift.String(target.map { $0.isLetter || $0.isNumber || $0 == "_" ? $0 : "_" })
            guard let first = name.first, first.isNumber else { return name }
            return "_\(name)"
        }
    }
#endif
