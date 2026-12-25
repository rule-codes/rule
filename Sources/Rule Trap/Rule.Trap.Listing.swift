#if Command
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
            private var gathering = Gathering()
            private var texts: [Swift.String: Rule.Trap.Text] = [:]

            package init() {}

            package mutating func add(_ module: Rule.Trap.Module) {
                gathering.index.count(module.files.map(\.tree))
                gathering.index.release(module.files.map(\.tree))
                for _ in 0..<2 {
                    for file in module.files { gathering.index.add(file.tree, module: module.name, own: module.own) }
                }
                for file in module.files {
                    gathering.gather(file.tree.all("items"), file: file.path, module: module)
                    texts[file.path] = .init(file.text)
                }
            }

            package func listing(reasons: [Rule.Reason] = []) -> Rule.Trap.Listing {
                gathering.listing(texts: texts, reasons: reasons)
            }
        }
    }
#endif
