#if Command
    package import Compiler
    package import Compiler_Symbol_Graph
    internal import Product_Macro
    internal import Rule

    extension Rule.Usage {
        @Memberwise
        package struct Name: Sendable, Hashable {
            package let module: Swift.String
            package let symbol: Swift.String
            package let kind: Swift.String
            package let word: Swift.String
        }
    }

    extension Rule.Usage.Name {
        package init?(module: Swift.String, symbol: Compiler.Symbol) {
            guard symbol.kind != "extension", let last = symbol.components.last else { return nil }
            var spelled = last
            let builder = symbol.kind == "type.method" && last.hasPrefix("build")
            if builder || ["init", "subscript"].contains(symbol.kind) || last.hasPrefix("init(") || last.hasPrefix("subscript(") {
                guard symbol.components.count > 1 else { return nil }
                spelled = symbol.components[symbol.components.count - 2]
            }
            let word = Self.word(spelled)
            guard !word.isEmpty else { return nil }
            self.init(module: module, symbol: symbol.name, kind: symbol.kind, word: word)
        }

        static func word(_ component: Swift.String) -> Swift.String {
            var text = Swift.Substring(component)
            if let open = text.firstIndex(of: "("), open != text.startIndex { text = text[..<open] }
            return Swift.String(text.filter { $0 != "`" })
        }
    }
#endif
