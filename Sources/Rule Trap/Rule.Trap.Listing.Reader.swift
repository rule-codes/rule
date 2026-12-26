#if Command
    internal import Path
    package import Rule
    package import Rule_Reason

    extension Rule.Trap.Listing {
        package struct Reader {
            private var gathering = Gathering()
            private var texts: [Rule.Trap.File: Rule.Trap.Text] = [:]

            package init() {}
        }
    }

    extension Rule.Trap.Listing.Reader {
        package mutating func add(_ module: Rule.Trap.Module) {
            gathering.gather(module)
            for file in module.files { texts[.init(package: module.package, path: file.path)] = .init(file.text) }
        }

        package func listing(reasons: [Swift.String: [Rule.Reason]] = [:]) -> Rule.Trap.Listing {
            .init(gathering, texts: texts, reasons: reasons)
        }
    }
#endif
