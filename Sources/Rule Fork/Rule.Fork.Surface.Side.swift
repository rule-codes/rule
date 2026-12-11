public import Compiler
public import Compiler_Symbol_Graph
public import Rule

extension Rule.Fork.Surface {
    public struct Side: Swift.Sendable, Swift.Hashable {
        public var nonsending: Swift.Bool
        public var roots: [Swift.String]
        public var groups: [Swift.String: Swift.String]

        public init(nonsending: Swift.Bool = false, roots: [Swift.String] = [], groups: [Swift.String: Swift.String] = [:]) {
            self.nonsending = nonsending
            self.roots = roots
            self.groups = groups
        }
    }
}

extension Rule.Fork.Surface.Side {
    public func declares(_ symbol: Compiler.Symbol) -> Swift.Bool {
        guard symbol.location.hasPrefix("file://") else { return false }
        let path = symbol.location.dropFirst(7)
        return !path.contains("/.build/") && roots.contains { path.hasPrefix($0.hasSuffix("/") ? $0 : $0 + "/") }
    }
}
