#if Command
    internal import Path
    package import Rule
    package import Rule_Reason

    extension Rule.Trap {
        package struct Listing {
            package let places: [Rule.Trap]
            package let undecided: [Rule.Trap]
            package let answered: [Rule.Trap]
        }
    }

    extension Rule.Trap.Listing {
        package static func of(_ modules: [Rule.Trap.Module], reasons: [Rule.Reason] = []) -> Rule.Trap.Listing {
            var reader = Reader()
            for module in modules { reader.add(module) }
            return reader.listing(reasons: reasons)
        }
    }

    extension Rule.Trap.Listing {
        package struct Reader {
            var gathering = Gathering()
            private var texts: [Path::Path: Rule.Trap.Text] = [:]

            package init() {}

            package mutating func add(_ module: Rule.Trap.Module) {
                gathering.gather(module)
                for file in module.files { texts[file.path] = .init(file.text) }
            }

            package func listing(reasons: [Rule.Reason] = []) -> Rule.Trap.Listing {
                gathering.listing(texts: texts, reasons: reasons)
            }
        }
    }
#endif
