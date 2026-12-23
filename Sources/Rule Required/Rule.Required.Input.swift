#if Command
    package import Compiler
    package import Compiler_Symbol_Graph
    package import Rule
    package import Rule_Index

    extension Rule.Required {
        package struct Input: Sendable {
            package let root: Swift.String
            package let targets: [Target]
            package let graphs: [Compiler.Symbol.Graph]
            package let sources: [Swift.String: Swift.String]
            package let tests: [Swift.String: Swift.String]
            package let records: [Swift.String: [Rule.Index.Occurrence]]
            package let isProduct: Swift.Bool

            package init(
                root: Swift.String,
                targets: [Target],
                graphs: [Compiler.Symbol.Graph],
                sources: [Swift.String: Swift.String],
                tests: [Swift.String: Swift.String],
                records: [Swift.String: [Rule.Index.Occurrence]],
                isProduct: Swift.Bool = false
            ) {
                self.root = root
                self.targets = targets
                self.graphs = graphs
                self.sources = sources
                self.tests = tests
                self.records = records
                self.isProduct = isProduct
            }
        }
    }

    extension Rule.Required.Input {
        package var modules: Swift.Set<Swift.String> {
            var found: Swift.Set<Swift.String> = ["Swift"]
            for graph in graphs {
                for relationship in graph.relationships where relationship.kind == "conformsTo" {
                    if let module = relationship.fallback.split(separator: ".").first { found.insert(Swift.String(module)) }
                }
            }
            return found
        }

        package var candidates: Swift.Set<Swift.String> {
            var found: Swift.Set<Swift.String> = []
            for (file, occurrences) in records where tests[file] != nil || sources[file] != nil {
                for occurrence in occurrences
                where occurrence.symbol.kind == .function && Rule.Required.Suite.isCandidate(occurrence.symbol.identifier) {
                    found.insert(occurrence.symbol.identifier)
                }
            }
            return found
        }
    }
#endif
