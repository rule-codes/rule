public import Compiler
public import Compiler_Symbol_Graph
public import Rule

extension Rule.Fork {
    @frozen public enum Surface {}
}

extension Rule.Fork.Surface {
    public static func gaps(
        upstream: [Compiler.Symbol.Graph],
        fork: [Compiler.Symbol.Graph],
        sides: (upstream: Side, fork: Side) = (Side(), Side())
    ) -> [Gap] {
        let theirs = Index(upstream)
        let ours = Index(fork)
        var gaps: [Gap] = []
        var matched: Swift.Set<Swift.String> = []
        for entry in theirs.entries {
            let symbol = entry.symbol
            if let found = ours.symbols[symbol.identifier] {
                let differences = Self.differences(upstream: symbol, fork: found.symbol, sides: sides)
                guard !differences.isEmpty else { continue }
                gaps.append(
                    Gap(
                        kind: .different,
                        module: entry.module,
                        symbol: symbol.name,
                        upstream: symbol.declaration,
                        fork: found.symbol.declaration,
                        message: differences.joined(separator: "; ")
                    )
                )
                continue
            }
            let named = ours.entries.filter {
                $0.symbol.components == symbol.components && theirs.symbols[$0.symbol.identifier] == nil
            }
            let near =
                named.first(where: {
                    Self.meaning(of: $0.symbol, on: sides.fork) == Self.meaning(of: symbol, on: sides.upstream)
                }) ?? named.first
            guard let near else {
                gaps.append(
                    Gap(
                        kind: .missing,
                        module: entry.module,
                        symbol: symbol.name,
                        upstream: symbol.declaration,
                        message: "the fork declares no \(symbol.kind) \(symbol.name)"
                    )
                )
                continue
            }
            matched.insert(near.symbol.identifier)
            var differences = Self.differences(upstream: symbol, fork: near.symbol, sides: sides)
            if near.module != entry.module {
                differences.insert("the module is \(near.module), upstream \(entry.module)", at: 0)
            }
            if differences.isEmpty { differences = ["the compiler's identifier is \(near.symbol.identifier), upstream \(symbol.identifier)"] }
            gaps.append(
                Gap(
                    kind: .different,
                    module: entry.module,
                    symbol: symbol.name,
                    upstream: symbol.declaration,
                    fork: near.symbol.declaration,
                    message: differences.joined(separator: "; ")
                )
            )
        }
        for relationship in theirs.relationships where ours.symbols[relationship.source] != nil {
            guard !ours.related.contains(relationship) else { continue }
            let source = theirs.symbols[relationship.source]
            gaps.append(
                Gap(
                    kind: .relationship,
                    module: source?.module ?? "",
                    symbol: source?.symbol.name ?? relationship.source,
                    upstream: theirs.text(relationship),
                    message: "the fork lacks: \(theirs.text(relationship))"
                )
            )
        }
        for entry in ours.entries where theirs.symbols[entry.symbol.identifier] == nil && !matched.contains(entry.symbol.identifier) {
            gaps.append(
                Gap(
                    kind: .added,
                    module: entry.module,
                    symbol: entry.symbol.name,
                    fork: entry.symbol.declaration,
                    message: "the upstream declares no \(entry.symbol.kind) \(entry.symbol.name)"
                )
            )
        }
        for relationship in ours.relationships where theirs.symbols[relationship.source] != nil {
            guard !theirs.related.contains(relationship) else { continue }
            let source = ours.symbols[relationship.source]
            gaps.append(
                Gap(
                    kind: .added,
                    module: source?.module ?? "",
                    symbol: source?.symbol.name ?? relationship.source,
                    fork: ours.text(relationship),
                    message: "the upstream lacks: \(ours.text(relationship))"
                )
            )
        }
        return gaps
    }

    static func differences(
        upstream: Compiler.Symbol,
        fork: Compiler.Symbol,
        sides: (upstream: Side, fork: Side)
    ) -> [Swift.String] {
        var differences: [Swift.String] = []
        if upstream.kind != fork.kind { differences.append("the kind is \(fork.kind), upstream \(upstream.kind)") }
        if upstream.access != fork.access { differences.append("the access is \(fork.access), upstream \(upstream.access)") }
        if upstream.spi != fork.spi { differences.append(fork.spi ? "it is SPI, upstream not" : "it is not SPI, upstream is") }
        if Self.meaning(of: upstream, on: sides.upstream) != Self.meaning(of: fork, on: sides.fork) {
            differences.append("the declaration differs")
        }
        if upstream.requirements != fork.requirements {
            differences.append(
                "its extension requires \(Self.shown(fork.requirements.joined(separator: ", "))), "
                    + "upstream \(Self.shown(upstream.requirements.joined(separator: ", ")))"
            )
        }
        let (theirs, ours) = (Self.lasting(upstream.availability), Self.lasting(fork.availability))
        if theirs != ours {
            differences.append("its availability is \(Self.shown(ours)), upstream \(Self.shown(theirs))")
        }
        return differences
    }

    static let marks = ["@concurrent", "nonisolated(nonsending)"]

    static func meaning(of symbol: Compiler.Symbol, on side: Side) -> Swift.String {
        var text = symbol.signature.replacing("@frozen", with: "")
        let words = symbol.declaration.split { !($0.isLetter || $0.isNumber || $0 == "_" || $0 == "@") }
        if words.contains("var"), !text.contains("{") { text += "{getset}" }
        guard words.contains("async"), words.contains("func") || words.contains("init") else { return text }
        var mark = Self.marks.first(where: { text.contains($0) }) ?? ""
        for explicit in Self.marks { text = text.replacing(explicit, with: "") }
        let isolated = words.contains("isolated") || words.contains(where: { $0.hasPrefix("@") && $0.hasSuffix("Actor") })
        guard side.declares(symbol) else { return text }
        if mark.isEmpty, !isolated { mark = side.nonsending ? Self.marks[1] : Self.marks[0] }
        return mark + text
    }

    static func lasting(_ availability: Swift.String) -> Swift.String {
        availability.split(separator: "; ").compactMap { entry -> Swift.String? in
            var words = entry.split(separator: " ").map { Swift.String($0) }
            if let index = words.firstIndex(of: "introduced"), index + 1 < words.count { words.removeSubrange(index...(index + 1)) }
            return words.count > 1 ? words.joined(separator: " ") : nil
        }.joined(separator: "; ")
    }

    static func shown(_ text: Swift.String) -> Swift.String {
        text.isEmpty ? "nothing" : text
    }
}
