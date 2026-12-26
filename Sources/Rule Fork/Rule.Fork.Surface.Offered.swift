#if Command
    package import Compiler
    package import Compiler_Symbol_Graph
    internal import Rule
    package import Version

    extension Rule.Fork.Surface {
        package struct Offered: Swift.Sendable {
            package var graphs: [Compiler.Symbol.Graph]
            package var withdrawn: [Swift.String]
            package var version: Version::Version.Tools

            package init(of upstream: [Compiler.Symbol.Graph], beside fork: [Compiler.Symbol.Graph], at version: Version::Version.Tools) {
                self.version = version
                let symbols = Swift.Dictionary(upstream.flatMap(\.symbols).map { ($0.identifier, $0) }) { first, _ in first }
                let parents = Swift.Dictionary(
                    upstream.flatMap(\.relationships).filter { ["memberOf", "extensionTo"].contains($0.kind) }.map { ($0.source, $0.target) }
                ) { first, _ in first }
                let gone = Swift.Set(
                    symbols.keys.filter { identifier in
                        sequence(first: identifier) { parents[$0] }.contains { symbols[$0].map { Self.isWithdrawn($0, at: version) } ?? false }
                    }
                )
                let blocks = Self.emptied(in: upstream, without: gone)
                let removed = gone.subtracting(fork.flatMap(\.symbols).map(\.identifier)).union(blocks)
                withdrawn = upstream.flatMap { graph in
                    graph.symbols.filter { gone.contains($0.identifier) && $0.kind != "extension" && !$0.isSynthesized }
                        .map { (identifier: $0.identifier, name: "\(graph.module).\($0.name)") }
                }.reduce(into: [Swift.String: Swift.String]()) { $0[$1.identifier] = $0[$1.identifier] ?? $1.name }.values.sorted()
                graphs = upstream.map { graph in
                    Compiler.Symbol.Graph(
                        module: graph.module,
                        symbols: graph.symbols.filter { !removed.contains($0.identifier) },
                        relationships: graph.relationships.filter { !removed.contains($0.source) && !removed.contains($0.target) }
                    )
                }
            }
        }
    }

    extension Rule.Fork.Surface.Offered {
        package var line: Swift.String? {
            guard !withdrawn.isEmpty else { return nil }
            let counted = withdrawn.count == 1 ? "1 symbol" : "\(withdrawn.count) symbols"
            return "the original has \(counted) only below macOS \(version), the version the fork declares, so a fork without them lacks nothing: "
                + withdrawn.joined(separator: ", ")
        }

        static func isWithdrawn(_ symbol: Compiler.Symbol, at version: Version::Version.Tools) -> Swift.Bool {
            symbol.availability.split(separator: "; ").contains { entry in
                let words = entry.split(separator: " ")
                guard let domain = words.first, ["macOS", "anyAppleOS"].contains(domain),
                    let index = words.firstIndex(of: "obsoleted"), index + 1 < words.count,
                    let obsoleted = Self.version(words[index + 1])
                else { return false }
                return obsoleted <= version
            }
        }

        private static func version(_ text: Swift.Substring) -> Version::Version.Tools? {
            let parts = text.split(separator: ".").compactMap { Swift.UInt($0) }
            guard let major = parts.first else { return nil }
            return .init(major: .init(major), minor: .init(parts.count > 1 ? parts[1] : 0), patch: parts.count > 2 && parts[2] > 0 ? .init(parts[2]) : nil)
        }

        private static func emptied(in graphs: [Compiler.Symbol.Graph], without gone: Swift.Set<Swift.String>) -> Swift.Set<Swift.String> {
            let relationships = graphs.flatMap(\.relationships)
            let members = relationships.filter { $0.kind == "memberOf" }
            let filled = Swift.Set(members.filter { !gone.contains($0.source) }.map(\.target))
                .union(relationships.filter { !["memberOf", "extensionTo"].contains($0.kind) }.map(\.source))
            let held = Swift.Set(members.map(\.target))
            let blocks = graphs.flatMap(\.symbols).filter { $0.kind == "extension" }.map(\.identifier)
            return Swift.Set(blocks.filter { held.contains($0) && !filled.contains($0) })
        }
    }
#endif
