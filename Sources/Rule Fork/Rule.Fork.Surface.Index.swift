#if Command
    import Compiler
    import Compiler_Symbol_Graph
    import Rule

    extension Rule.Fork.Surface {
        struct Index {
            var entries: [(module: Swift.String, symbol: Compiler.Symbol)] = []
            var symbols: [Swift.String: (module: Swift.String, symbol: Compiler.Symbol)] = [:]
            var relationships: [Compiler.Symbol.Relationship] = []
            var related: Swift.Set<Compiler.Symbol.Relationship> = []
            var fallbacks: [Swift.String: Swift.String] = [:]
            var parents: [Swift.String: Swift.String] = [:]
            var protocols: [Swift.String: Swift.String] = [:]
            var supertypes: [Swift.String: [Swift.String]] = [:]
            var passing: Swift.Set<Swift.String> = []

            init(_ graphs: [Compiler.Symbol.Graph]) {
                let blocks = Self.blocks(in: graphs)
                for graph in graphs.map({ Self.settled($0, blocks) }) {
                    if graph.symbols.contains(where: Self.isImported) { passing.insert(graph.module) }
                    for symbol in graph.symbols where !symbol.isSynthesized {
                        if let known = symbols[symbol.identifier]?.symbol, !known.location.isEmpty || symbol.location.isEmpty { continue }
                        symbols[symbol.identifier] = (module: graph.module, symbol: symbol)
                    }
                    for relationship in graph.relationships where !relationship.source.contains("::SYNTHESIZED::") {
                        if !relationship.fallback.isEmpty { fallbacks[relationship.target] = relationship.fallback }
                        if relationship.kind == "memberOf" { parents[relationship.source] = relationship.target }
                        if relationship.kind == "requirementOf" { protocols[relationship.source] = relationship.target }
                        if relationship.kind == "conformsTo" || relationship.kind == "extensionTo" {
                            supertypes[relationship.source, default: []].append(relationship.target)
                        }
                        let plain = Compiler.Symbol.Relationship(
                            kind: relationship.kind,
                            source: relationship.source,
                            target: relationship.target,
                            requirements: relationship.requirements
                        )
                        if related.insert(plain).inserted { relationships.append(plain) }
                    }
                }
                entries = symbols.values.sorted {
                    ($0.module, $0.symbol.name, $0.symbol.identifier) < ($1.module, $1.symbol.name, $1.symbol.identifier)
                }
                relationships.sort { ($0.source, $0.kind, $0.target, $0.requirements) < ($1.source, $1.kind, $1.target, $1.requirements) }
            }
        }
    }

    extension Rule.Fork.Surface.Index {
        static func isImported(_ symbol: Compiler.Symbol) -> Swift.Bool {
            (symbol.identifier.hasPrefix("c:") || symbol.identifier.hasPrefix("s:So")) && !symbol.location.hasSuffix(".swift")
        }

        func passes(_ symbol: Compiler.Symbol, through module: Swift.String) -> Swift.Bool {
            Self.isImported(symbol) && passing.contains(module)
        }

        static func blocks(in graphs: [Compiler.Symbol.Graph]) -> [Swift.String: Swift.String] {
            var blocks: [Swift.String: Swift.String] = [:]
            for graph in graphs {
                for symbol in graph.symbols where symbol.kind == "extension" {
                    let type = graph.relationships.first { $0.kind == "extensionTo" && $0.source == symbol.identifier }?.target ?? symbol.name
                    blocks[symbol.identifier] = "extension of \(type) in \(graph.module) where \(symbol.requirements.sorted().joined(separator: ", "))"
                }
            }
            return blocks
        }

        static func settled(_ graph: Compiler.Symbol.Graph, _ blocks: [Swift.String: Swift.String]) -> Compiler.Symbol.Graph {
            Compiler.Symbol.Graph(
                module: graph.module,
                symbols: graph.symbols.map { symbol in
                    guard let block = blocks[symbol.identifier] else { return symbol }
                    return Compiler.Symbol(
                        identifier: block,
                        kind: symbol.kind,
                        components: symbol.components,
                        access: symbol.access,
                        declaration: symbol.declaration,
                        requirements: symbol.requirements,
                        constraints: symbol.constraints,
                        location: symbol.location,
                        line: symbol.line,
                        signature: symbol.signature,
                        availability: symbol.availability,
                        spi: symbol.spi
                    )
                },
                relationships: graph.relationships.map { relationship in
                    Compiler.Symbol.Relationship(
                        kind: relationship.kind,
                        source: blocks[relationship.source] ?? relationship.source,
                        target: blocks[relationship.target] ?? relationship.target,
                        fallback: relationship.fallback,
                        requirements: relationship.requirements
                    )
                }
            )
        }

        func implicit(_ text: Swift.String, of symbol: Compiler.Symbol) -> Swift.String {
            var ancestors: [(reference: Swift.String, arguments: Swift.String)] = []
            var child = symbol.identifier
            while let parent = parents[child], let type = symbols[parent]?.symbol {
                ancestors.append((reference: "<\(parent)>", arguments: Self.arguments(of: type)))
                child = parent
            }
            var result = text
            for (depth, outer) in ancestors.enumerated() where !outer.arguments.isEmpty {
                for inner in ancestors[..<depth] {
                    result = result.replacing(outer.reference + outer.arguments + inner.reference, with: inner.reference)
                }
            }
            for type in ancestors where !type.arguments.isEmpty {
                result = result.replacing(type.reference + type.arguments, with: type.reference)
            }
            return result
        }

        static func arguments(of type: Compiler.Symbol) -> Swift.String {
            guard let name = type.components.last, let start = type.declaration.firstRange(of: name + "<") else { return "" }
            var depth = 0
            var parameters: [Swift.String] = []
            var parameter = ""
            for character in type.declaration[start.upperBound...] {
                if depth == 0, character == ">" { break }
                if depth == 0, character == "," {
                    parameters.append(parameter)
                    parameter = ""
                    continue
                }
                if character == "<" || character == "(" { depth += 1 }
                if character == ">" || character == ")" { depth -= 1 }
                parameter.append(character)
            }
            parameters.append(parameter)
            let names = parameters.map { parameter in
                let named = parameter.prefix { $0 != ":" }.split(separator: " ")
                return (named.first == "each" ? "repeat" : "") + named.drop { $0 == "let" }.joined()
            }
            return "<\(names.joined(separator: ","))>"
        }

        func requirements(of symbol: Compiler.Symbol) -> [Swift.String] {
            guard let parent = parents[symbol.identifier], let type = symbols[parent]?.symbol else { return symbol.requirements }
            return symbol.requirements.filter { !type.constraints.contains($0) }
        }

        func access(of symbol: Compiler.Symbol) -> Swift.String {
            guard symbol.kind != "extension" else { return "public" }
            guard symbol.access == "open", symbol.identifier.hasPrefix("s:") else { return symbol.access }
            guard let parent = parents[symbol.identifier] else { return symbol.access }
            return symbols[parent].map { $0.symbol.kind != "extension" } ?? false ? symbol.access : "public"
        }

        func isIsolatedToItsActor(_ symbol: Compiler.Symbol) -> Swift.Bool {
            guard let parent = parents[symbol.identifier] ?? protocols[symbol.identifier], isActor(parent) else { return false }
            return !symbol.declaration.split(whereSeparator: { !$0.isLetter }).contains { $0 == "nonisolated" || $0 == "static" }
        }

        func isActor(_ identifier: Swift.String) -> Swift.Bool {
            var pending = [identifier]
            var seen: Swift.Set<Swift.String> = []
            while let type = pending.popLast() {
                guard seen.insert(type).inserted else { continue }
                if type == "s:ScA" || symbols[type]?.symbol.declaration.split(separator: " ").contains("actor") == true { return true }
                pending += supertypes[type] ?? []
            }
            return false
        }

        func name(_ identifier: Swift.String) -> Swift.String {
            symbols[identifier]?.symbol.name ?? fallbacks[identifier] ?? identifier
        }

        func text(_ relationship: Compiler.Symbol.Relationship) -> Swift.String {
            let text = "\(name(relationship.source)) \(relationship.kind) \(name(relationship.target))"
            return relationship.requirements.isEmpty ? text : "\(text) where \(relationship.requirements)"
        }
    }
#endif
