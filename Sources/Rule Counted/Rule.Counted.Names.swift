#if Command
    package import Rule

    extension Rule.Counted {
        package struct Names: Sendable, Hashable {
            private let overloaded: Swift.Set<Swift.String>
            private let constrained: Swift.Set<Swift.String>
        }
    }

    extension Rule.Counted.Names {
        package init(_ declarations: [Rule.Counted.Declaration]) {
            let live = declarations.filter { $0.kind != .enumCase && !$0.stored && !$0.isExcluded }
            var spellings: Swift.Set<Swift.String> = []
            var overloaded: Swift.Set<Swift.String> = []
            var clauses: [Swift.String: Swift.Set<Swift.String>] = [:]
            for declaration in live {
                if !spellings.insert(declaration.spelled).inserted { overloaded.insert(declaration.spelled) }
                clauses[declaration.signature, default: []].insert(declaration.constrained)
            }
            self.overloaded = overloaded
            self.constrained = Swift.Set(clauses.filter { $0.value.count > 1 }.keys)
        }

        package func name(of declaration: Rule.Counted.Declaration) -> Swift.String {
            if constrained.contains(declaration.signature) { return declaration.constrained }
            return overloaded.contains(declaration.spelled) ? declaration.signature : declaration.spelled
        }

        func records(of declaration: Rule.Counted.Declaration) -> [Swift.String] {
            var records = [declaration.constrained]
            if !constrained.contains(declaration.signature) {
                records.append(declaration.signature)
                if !overloaded.contains(declaration.spelled) { records.append(declaration.spelled) }
            }
            return records.map(Rule.Counted.Declaration.compared)
        }
    }
#endif
