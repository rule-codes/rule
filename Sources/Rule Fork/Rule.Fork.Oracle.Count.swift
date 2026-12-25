#if Command
    package import Rule
    package import Rule_Sweep
    internal import Package

    extension Rule.Fork.Oracle {
        package struct Count: Swift.Sendable, Swift.Equatable {
            package var upstream: Swift.Int
            package var own: Swift.Int

            init(upstream: Swift.Int = 0, own: Swift.Int = 0) {
                self.upstream = upstream
                self.own = own
            }

            package init(reports: [Swift.String], ended: [Rule.Sweep.XUnit.Failure] = [], upstream targets: [Swift.String]) {
                let modules = Swift.Set(targets.map { Package::Package.Module(of: $0).name })
                self.init()
                for (name, module) in Rule.Sweep.XUnit(reports: reports).modules {
                    if modules.contains(name) {
                        upstream += module.tests
                    } else {
                        own += module.tests
                    }
                }
                for test in ended {
                    if modules.contains(Listing.module(of: test.suite)) { upstream += 1 } else { own += 1 }
                }
            }
        }
    }
#endif
