#if Command
    package import Compiler
    package import Compiler_Symbol_Graph
    package import Rule
    internal import Standard_Library_Extensions
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Text

    extension Rule.Fork {
        package enum Surface {}
    }

    extension Rule.Fork.Surface {
        package static func gaps(
            upstream: [Compiler.Symbol.Graph],
            fork: [Compiler.Symbol.Graph],
            sides: (upstream: Side, fork: Side) = (Side(), Side())
        ) -> [Gap] {
            let theirs = Index(upstream)
            let ours = Index(fork)
            var gaps: [Gap] = []
            var matched: Swift.Set<Swift.String> = []
            let byComponents = Dictionary(grouping: ours.entries, by: \.symbol.components)
            for entry in theirs.entries {
                let symbol = entry.symbol
                if let found = ours.symbols[symbol.identifier] {
                    let differences = Self.differences(upstream: symbol, fork: found.symbol, indices: (theirs, ours), sides: sides)
                    guard !differences.isEmpty else { continue }
                    gaps.append(
                        Gap(
                            kind: symbol.spi ? .spi : .different,
                            module: entry.module,
                            symbol: symbol.name,
                            upstream: symbol.declaration,
                            fork: found.symbol.declaration,
                            message: differences.joined(separator: "; "),
                            group: Self.group(of: symbol, on: sides.upstream)
                        )
                    )
                    continue
                }
                let named = (byComponents[symbol.components] ?? []).filter {
                    theirs.symbols[$0.symbol.identifier] == nil && !matched.contains($0.symbol.identifier)
                }
                let near =
                    named.first(where: {
                        Self.meaning(of: $0.symbol, in: ours, on: sides.fork) == Self.meaning(of: symbol, in: theirs, on: sides.upstream)
                    }) ?? named.first
                guard let near else {
                    if ours.passes(symbol, through: entry.module) { continue }
                    let group = Self.group(of: symbol, on: sides.upstream)
                    gaps.append(
                        Gap(
                            kind: symbol.spi ? .spi : .missing,
                            module: entry.module,
                            symbol: symbol.name,
                            upstream: symbol.declaration,
                            message: "the fork declares no \(symbol.kind) \(symbol.name)\(Self.shown(spi: symbol.spi, group))",
                            group: group
                        )
                    )
                    continue
                }
                matched.insert(near.symbol.identifier)
                var differences = Self.differences(upstream: symbol, fork: near.symbol, indices: (theirs, ours), sides: sides)
                if near.module != entry.module {
                    differences.insert("the module is \(near.module), upstream \(entry.module)", at: 0)
                }
                if differences.isEmpty {
                    guard Self.placeless(near.symbol.identifier) != Self.placeless(symbol.identifier) else { continue }
                    differences = ["the compiler's identifier is \(near.symbol.identifier), upstream \(symbol.identifier)"]
                }
                gaps.append(
                    Gap(
                        kind: symbol.spi ? .spi : .different,
                        module: entry.module,
                        symbol: symbol.name,
                        upstream: symbol.declaration,
                        fork: near.symbol.declaration,
                        message: differences.joined(separator: "; "),
                        group: Self.group(of: symbol, on: sides.upstream)
                    )
                )
            }
            for relationship in theirs.relationships where ours.symbols[relationship.source] != nil {
                guard !ours.related.contains(relationship) else { continue }
                if let target = theirs.symbols[relationship.target], ours.symbols[relationship.target] == nil,
                    ours.passes(target.symbol, through: target.module)
                {
                    continue
                }
                let source = theirs.symbols[relationship.source]
                let spi = source?.symbol.spi == true
                gaps.append(
                    Gap(
                        kind: spi ? .spi : .relationship,
                        module: source?.module ?? "",
                        symbol: source?.symbol.name ?? relationship.source,
                        upstream: theirs.text(relationship),
                        message: "the fork lacks: \(theirs.text(relationship))",
                        group: source.map { Self.group(of: $0.symbol, on: sides.upstream) } ?? ""
                    )
                )
            }
            for entry in ours.entries where theirs.symbols[entry.symbol.identifier] == nil && !matched.contains(entry.symbol.identifier) {
                if theirs.passes(entry.symbol, through: entry.module) { continue }
                gaps.append(
                    Gap(
                        kind: .added,
                        module: entry.module,
                        symbol: entry.symbol.name,
                        fork: entry.symbol.declaration,
                        message: "the upstream declares no \(entry.symbol.kind) \(entry.symbol.name)",
                        group: Self.group(of: entry.symbol, on: sides.fork)
                    )
                )
            }
            for relationship in ours.relationships where theirs.symbols[relationship.source] != nil {
                guard !theirs.related.contains(relationship) else { continue }
                if let target = ours.symbols[relationship.target], theirs.symbols[relationship.target] == nil,
                    theirs.passes(target.symbol, through: target.module)
                {
                    continue
                }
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
            indices: (upstream: Index, fork: Index),
            sides: (upstream: Side, fork: Side)
        ) -> [Swift.String] {
            var differences: [Swift.String] = []
            if upstream.kind != fork.kind { differences.append("the kind is \(fork.kind), upstream \(upstream.kind)") }
            let access = (upstream: indices.upstream.access(of: upstream), fork: indices.fork.access(of: fork))
            if access.upstream != access.fork { differences.append("the access is \(access.fork), upstream \(access.upstream)") }
            if upstream.spi != fork.spi { differences.append(fork.spi ? "it is SPI, upstream not" : "it is not SPI, upstream is") }
            if Self.meaning(of: upstream, in: indices.upstream, on: sides.upstream)
                != Self.meaning(of: fork, in: indices.fork, on: sides.fork)
            {
                differences.append("the declaration differs")
            }
            let requirements = (upstream: indices.upstream.requirements(of: upstream), fork: indices.fork.requirements(of: fork))
            if Swift.Set(requirements.upstream.map(Self.existential)) != Swift.Set(requirements.fork.map(Self.existential)) {
                let shown = (upstream: requirements.upstream.joined(separator: ", "), fork: requirements.fork.joined(separator: ", "))
                differences.append("its extension requires \(Self.shown(shown.fork)), upstream \(Self.shown(shown.upstream))")
            }
            let (theirs, ours) = (Self.lasting(upstream.availability), Self.lasting(fork.availability))
            if theirs != ours {
                differences.append("its availability is \(Self.shown(ours)), upstream \(Self.shown(theirs))")
            }
            return differences
        }

        static let marks = ["@concurrent", "nonisolated(nonsending)"]

        static func meaning(of symbol: Compiler.Symbol, in index: Index, on side: Side) -> Swift.String {
            let signature = Self.undiagnosed(symbol.signature).replacing("@frozen", with: "")
            var text = index.implicit(Self.voided(Self.existential(signature)), of: symbol)
            let words = Self.undiagnosed(symbol.declaration).split { !($0.isLetter || $0.isNumber || $0 == "_" || $0 == "@") }
            if words.contains("var"), !text.contains("{") { text += "{getset}" }
            if words.contains("let"), !text.contains("{"), let range = text.firstRange(of: "staticlet") {
                text = text[..<range.lowerBound] + "staticvar" + text[range.upperBound...] + "{get}"
            }
            if side.declares(symbol) { text = text.replacing(/#file(?![A-Za-z])/, with: side.concise ? "#fileID" : "#filePath") }
            guard Self.isAsynchronous(symbol.declaration), words.contains("func") || words.contains("init") else { return text }
            var mark = Self.marks.first(where: { text.contains($0) }) ?? ""
            for explicit in Self.marks { text = text.replacing(explicit, with: "") }
            let isolated =
                words.contains("isolated") || words.contains(where: { $0.hasPrefix("@") && $0.hasSuffix("Actor") })
                || index.isIsolatedToItsActor(symbol)
            guard side.declares(symbol) else { return text }
            if mark.isEmpty, !isolated { mark = side.nonsending ? Self.marks[1] : Self.marks[0] }
            return mark + text
        }

        static func isAsynchronous(_ declaration: Swift.String) -> Swift.Bool {
            var depth = 0
            var own = ""
            for character in declaration {
                if character == "(" { depth += 1 }
                if depth == 0 { own.append(character) }
                if character == ")" { depth -= 1 }
            }
            let effects = own.firstRange(of: "->").map { own[..<$0.lowerBound] } ?? own[...]
            var words = effects.split { !$0.isLetter }
            if let function = words.firstIndex(of: "func"), function + 1 < words.count { words.remove(at: function + 1) }
            return words.contains("async")
        }

        static func undiagnosed(_ declaration: Swift.String) -> Swift.String {
            declaration.replacing(/@diagnose\((?:"(?:\\.|[^"\\])*"|[^")])*\)\s*/, with: "")
        }

        static func voided(_ text: Swift.String) -> Swift.String {
            text.replacing("<s:s4Voida>", with: "()")
        }

        static func existential(_ text: Swift.String) -> Swift.String {
            var result = ""
            var rest = Swift.Substring(text)
            while let range = rest.firstRange(of: "any") {
                let before = rest[..<range.lowerBound]
                let after = rest[range.upperBound...]
                let previous = before.last ?? result.last
                let starts = previous.map { !($0.isLetter || $0.isNumber || $0 == "_") } ?? true
                let next = after.first
                let ends = next == "<" || next == "(" || next == " " && after.dropFirst().first.map { $0.isLetter || $0 == "(" } == true
                result += before
                if !(starts && ends) { result += "any" }
                rest = (starts && ends && next == " ") ? after.dropFirst() : after
            }
            return Self.unwrapped(result + rest)
        }

        static func unwrapped(_ text: Swift.String) -> Swift.String {
            text.replacing(/\((?<type><[^<>]*>|[A-Za-z0-9_.]+)\)(?<mark>[?!])/) { "\($0.type)\($0.mark)" }
        }

        static func lasting(_ availability: Swift.String) -> Swift.String {
            availability.split(separator: "; ").compactMap { entry -> Swift.String? in
                var words = entry.split(separator: " ").map { Swift.String($0) }
                if let index = words.firstIndex(of: "introduced"), index + 1 < words.count { words.removeSubrange(index...(index + 1)) }
                return words.count > 1 ? words.joined(separator: " ") : nil
            }.joined(separator: "; ")
        }

        static func placeless(_ identifier: Swift.String) -> Swift.String {
            identifier.replacing(/^c:@CM@(?<module>[^@]+)@objc\(/) { "c:@M@\($0.module)@objc(" }
        }

        static func shown(_ text: Swift.String) -> Swift.String {
            text.isEmpty ? "nothing" : text
        }

        static func group(of symbol: Compiler.Symbol, on side: Side) -> Swift.String {
            symbol.spi ? side.groups[symbol.identifier] ?? "" : ""
        }

        static func shown(spi: Swift.Bool, _ group: Swift.String) -> Swift.String {
            guard spi else { return "" }
            return group.isEmpty ? " (SPI)" : " (SPI \(group))"
        }
    }

    extension Rule.Fork.Surface {
        package static func line(unmeasured checkout: Swift.String, reason: Swift.String) -> Swift.String {
            "rule codes fork surface: \(checkout): not compared: \(reason)"
        }

        package static func cause(in output: Swift.String) -> Swift.String {
            let lines = output.split(whereSeparator: \.isNewline).map { Self.plain(Swift.String($0)) }
            let errors = lines.filter { $0.contains("error: ") }
            let diagnostic = errors.first { line in
                guard let range = line.firstRange(of: ": error: ") else { return false }
                let place = line[..<range.lowerBound].split(separator: ":", omittingEmptySubsequences: false)
                return place.count >= 3 && place.suffix(2).allSatisfy { !$0.isEmpty && $0.allSatisfy(\.isNumber) }
            }
            return Swift.String((diagnostic ?? errors.first ?? "").trimmingPrefix(while: \.isWhitespace))
        }

        static func plain(_ text: Swift.String) -> Swift.String {
            var bytes: [Swift.UInt8] = []
            var iterator = text.utf8.makeIterator()
            while let byte = iterator.next() {
                guard byte == 0x1B else {
                    bytes.append(byte)
                    continue
                }
                switch iterator.next() {
                case 0x5B:
                    while let next = iterator.next(), !(0x40...0x7E).contains(next) {}

                case 0x5D:
                    var previous: Swift.UInt8 = 0
                    while let next = iterator.next(), next != 0x07, !(previous == 0x1B && next == 0x5C) { previous = next }

                default:
                    break
                }
            }
            return Swift.String(decoding: bytes, as: Swift.UTF8.self)
        }
    }

    extension Rule.Fork.Surface {
        package static func groups(
            of graphs: [Compiler.Symbol.Graph],
            text: (Swift.String) -> Swift.String?
        ) -> [Swift.String: Swift.String] {
            var sources: [Swift.String: Swift.String?] = [:]
            var groups: [Swift.String: Swift.String] = [:]
            for graph in graphs {
                for symbol in graph.symbols where symbol.spi && symbol.line > 0 && symbol.location.hasPrefix("file://") {
                    let path = Swift.String(symbol.location.dropFirst(7))
                    if sources[path] == nil { sources[path] = .some(text(path)) }
                    guard case .some(.some(let source)) = sources[path] else { continue }
                    let group = Self.group(at: Swift.Int(symbol.line.underlying), in: source)
                    if !group.isEmpty { groups[symbol.identifier] = group }
                }
            }
            return groups
        }

        package static func group(at line: Swift.Int, in source: Swift.String) -> Swift.String {
            let tree = Parser.parse(source: source)
            let converter = SourceLocationConverter(fileName: "", tree: tree)
            let token = tree.tokens(viewMode: .sourceAccurate).first {
                converter.location(for: $0.positionAfterSkippingLeadingTrivia).line == line
            }
            var node = token.map(Syntax.init)
            while let current = node {
                if let attributes = current.asProtocol((any WithAttributesSyntax).self)?.attributes {
                    for element in attributes {
                        guard let attribute = element.as(AttributeSyntax.self),
                            attribute.attributeName.trimmedDescription == "_spi"
                        else { continue }
                        return attribute.arguments?.trimmedDescription ?? ""
                    }
                }
                node = current.parent
            }
            return ""
        }
    }

    extension Rule.Fork.Surface {
        package static func spi(of graphs: [Compiler.Symbol.Graph], on side: Rule.Fork.Surface.Side) -> [Compiler.Symbol.Graph] {
            graphs.compactMap { graph in
                let symbols = graph.symbols.filter { $0.spi && !$0.isSynthesized && side.declares($0) }
                guard !symbols.isEmpty else { return nil }
                let identifiers = Swift.Set(symbols.map(\.identifier))
                let relationships = graph.relationships.filter { identifiers.contains($0.source) || identifiers.contains($0.target) }
                return Compiler.Symbol.Graph(module: graph.module, symbols: symbols, relationships: relationships)
            }
        }
    }
#endif
