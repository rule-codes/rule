public import JSON
public import Rule_Model

extension Rule.Sweep {
    /// The library targets the Embedded sweep builds of a package, from `swift package dump-package`.
    ///
    /// Every regular target that can be freestanding: not one that integrates Foundation or the standard library's
    /// Codable (its name ends in "Integration"), not test support (its name ends in "Test Support", or it lives
    /// under `Tests`), and not one that links swift-syntax, directly or through targets of its own package:
    /// swift-syntax does not compile in Embedded Swift. A target that only uses a macro is in: the macro is built
    /// for the host. A target whose sources import Testing or XCTest is out too, which the dump cannot show; the
    /// caller reads the sources.
    public enum Embedded {
        /// The names of the targets, in the order of the dump.
        public static func targets(of dump: JSON) -> [Swift.String] {
            let targets = dump["targets"].array ?? []
            var by: [Swift.String: JSON] = [:]
            for target in targets { by[Swift.String(target["name"])] = target }
            var linking: [Swift.String: Swift.Bool] = [:]
            func links(_ name: Swift.String) -> Swift.Bool {
                if let known = linking[name] { return known }
                guard let target = by[name], Swift.String(target["type"]) != "macro" else { return false }
                linking[name] = false
                let found = (target["dependencies"].array ?? []).contains { dependency in
                    if let named = dependency["target"].array?.first {
                        return links(Swift.String(named))
                    }
                    if let product = dependency["product"].array, let name = product.first {
                        let package = product.count > 1 ? Swift.String(product[1]).lowercased() : ""
                        return package == "swift-syntax" || syntax(Swift.String(name))
                    }
                    if let named = dependency["byName"].array?.first {
                        let name = Swift.String(named)
                        return by[name] != nil ? links(name) : syntax(name)
                    }
                    return false
                }
                linking[name] = found
                return found
            }
            return targets.compactMap { target in
                let name = Swift.String(target["name"])
                guard Swift.String(target["type"]) == "regular",
                    !Swift.String(target["path"]).hasPrefix("Tests"),
                    !name.hasSuffix("Integration"),
                    !name.hasSuffix("Test Support"),
                    !links(name)
                else { return nil }
                return name
            }
        }

        /// Whether a product is one of swift-syntax's.
        static func syntax(_ product: Swift.String) -> Swift.Bool {
            let exact: Swift.Set<Swift.String> = [
                "SwiftCompilerPlugin", "SwiftDiagnostics", "SwiftOperators", "SwiftBasicFormat", "SwiftIDEUtils",
                "SwiftRefactor", "SwiftLexicalLookup", "SwiftIfConfig", "SwiftWarningControl",
            ]
            return exact.contains(product) || product.hasPrefix("SwiftSyntax") || product.hasPrefix("SwiftParser")
        }

        /// Whether a Swift source imports Testing or XCTest, with any attribute or access level before `import`.
        public static func imports(test source: Swift.String) -> Swift.Bool {
            let words: Swift.Set<Swift.Substring> = ["@testable", "@_exported", "public", "package", "internal"]
            for line in source.split(separator: "\n", omittingEmptySubsequences: true) {
                var tokens = line.split(whereSeparator: { $0 == " " || $0 == "\t" })[...]
                while let first = tokens.first, words.contains(first) { tokens = tokens.dropFirst() }
                guard tokens.first == "import", tokens.count > 1 else { continue }
                let module = tokens[tokens.startIndex + 1].prefix { $0.isLetter || $0.isNumber || $0 == "_" }
                if module == "Testing" || module == "XCTest" { return true }
            }
            return false
        }
    }
}
