#if Command
    package import Lint
    package import Lint_Place

    extension Lint.Seam {

        package static func isModelEnvironment(_ index: Lint.Source.Index) -> Swift::Bool {
            let environment = index.environment
            let declared = Swift::Set(environment.values.keys)
            let types = environment.values.values.reduce(into: Swift::Set<Swift::String>()) { $0.formUnion($1) }
            guard !environment.reads.isEmpty, environment.reads.isSubset(of: declared) else { return false }
            guard !types.contains("any"), !types.contains(where: { isService($0, in: index) }) else { return false }
            return types.contains { index.kinds[$0] != nil }
        }

        private static func isService(_ type: Swift::String, in index: Lint.Source.Index) -> Swift::Bool {
            if isWorker(type, kinds: index.kinds[type] ?? [], in: index) { return true }
            return (index.environment.holds[type] ?? []).contains { isWorker($0, kinds: index.kinds(of: $0), in: index) }
        }

        private static func isWorker(
            _ type: Swift::String,
            kinds: Swift::Set<Lint.Source.Index.Kind>,
            in index: Lint.Source.Index
        ) -> Swift::Bool {
            index.environment.working.contains(type) || !kinds.isDisjoint(with: [.`class`, .`actor`, .`protocol`])
        }
    }
#endif
