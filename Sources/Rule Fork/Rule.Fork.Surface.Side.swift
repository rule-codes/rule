#if Command
    package import Compiler
    package import Compiler_Symbol_Graph
    internal import Rule

    extension Rule.Fork.Surface {
        package struct Side: Swift.Sendable, Swift.Hashable {
            package var nonsending: Swift.Bool
            package var roots: [Swift.String]
            package var groups: [Swift.String: Swift.String]

            package init(nonsending: Swift.Bool = false, roots: [Swift.String] = [], groups: [Swift.String: Swift.String] = [:]) {
                self.nonsending = nonsending
                self.roots = roots
                self.groups = groups
            }
        }
    }

    extension Rule.Fork.Surface.Side {
        package func declares(_ symbol: Compiler.Symbol) -> Swift.Bool {
            guard symbol.location.hasPrefix("file://") else { return false }
            let path = symbol.location.dropFirst(7)
            return !path.contains("/.build/") && roots.contains { path.hasPrefix($0.hasSuffix("/") ? $0 : $0 + "/") }
        }
    }
#endif
