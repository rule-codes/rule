public import Compiler
public import Compiler_Symbol_Graph
public import Rule

extension Rule.Usage {
    public struct Name: Sendable, Hashable {
        public let module: Swift.String
        public let symbol: Swift.String
        public let kind: Swift.String
        public let word: Swift.String

        public init(module: Swift.String, symbol: Swift.String, kind: Swift.String, word: Swift.String) {
            self.module = module
            self.symbol = symbol
            self.kind = kind
            self.word = word
        }
    }
}

extension Rule.Usage.Name {
    public init?(module: Swift.String, symbol: Compiler.Symbol) {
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
