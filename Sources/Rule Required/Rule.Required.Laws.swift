#if Command
    package import Rule
    package import Rule_Index

    extension Rule.Required {
        package struct Laws: Hashable, Sendable {
            package let suites: [Swift.String: Swift.Set<Swift.String>]
            package let requirements: [Swift.String: Swift.Set<Swift.String>]
            package let refinements: [Swift.String: Swift.Set<Swift.String>]

            package init(
                suites: [Swift.String: Swift.Set<Swift.String>] = [:],
                requirements: [Swift.String: Swift.Set<Swift.String>] = [:],
                refinements: [Swift.String: Swift.Set<Swift.String>] = [:]
            ) {
                self.suites = suites
                self.requirements = requirements
                self.refinements = refinements
            }
        }
    }

    extension Rule.Required.Laws {
        package init(
            demangled: [Swift.String: Swift.String],
            names: [Swift.String: Swift.String],
            refinements: [Swift.String: Swift.Set<Swift.String>],
            requirements: [Swift.String: Swift.Set<Swift.String>]
        ) {
            var identifiers: [Swift.String: Swift.String] = [:]
            for (identifier, name) in names { identifiers[name] = identifier }
            var suites: [Swift.String: Swift.Set<Swift.String>] = [:]
            for (function, text) in demangled {
                guard let suite = Rule.Required.Suite(demangled: text) else { continue }
                suites[function] = Self.closure(of: suite.constraints.compactMap { identifiers[$0] }, in: refinements)
            }
            self.init(suites: suites, requirements: requirements, refinements: refinements)
        }

        static func closure(of identifiers: [Swift.String], in refinements: [Swift.String: Swift.Set<Swift.String>]) -> Swift.Set<Swift.String> {
            var covered: Swift.Set<Swift.String> = []
            var waiting = identifiers
            while let next = waiting.popLast() {
                guard covered.insert(next).inserted else { continue }
                waiting += refinements[next] ?? []
            }
            return covered
        }

        package static func requirements(in occurrences: [Rule.Index.Occurrence]) -> [Swift.String: Swift.Set<Swift.String>] {
            var found: [Swift.String: Swift.Set<Swift.String>] = [:]
            for occurrence in occurrences {
                for relation in occurrence.relations where relation.roles.contains(.child) && relation.symbol.kind == .interface {
                    found[relation.symbol.identifier, default: []].insert(occurrence.symbol.name.filter { $0 != "`" })
                }
            }
            return found
        }

        package static func refinements(in occurrences: [Rule.Index.Occurrence]) -> [Swift.String: Swift.Set<Swift.String>] {
            var found: [Swift.String: Swift.Set<Swift.String>] = [:]
            for occurrence in occurrences where occurrence.symbol.kind == .interface {
                found[occurrence.symbol.identifier, default: []].formUnion([])
                for relation in occurrence.relations where relation.roles.contains(.base) && relation.symbol.kind == .interface {
                    found[relation.symbol.identifier, default: []].insert(occurrence.symbol.identifier)
                }
            }
            return found
        }
    }
#endif
