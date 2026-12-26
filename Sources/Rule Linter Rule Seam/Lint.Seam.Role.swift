#if Command
    package import Git
    package import Lint_Place

    extension Lint.Seam {

        package enum Role {}
    }

    extension Lint.Seam.Role {

        package static let root: Swift::Set<Swift::String> = [
            "Words", "View", "SQL", "Schema", "API", "Remote", "Store", "HTML", "Site", "MCP", "Command", "Dependency", "Feature",
            "Test Support",
        ]

        internal static let rootOnly: Swift::Set<Swift::String> = [
            "Words", "View", "SQL", "Schema", "API", "Remote", "Store", "HTML", "Site", "MCP", "Dependency", "Feature",
        ]

        internal static let hostForbidden: Swift::Set<Swift::String> = rootOnly.union(["SwiftUI", "Intents", "App"])

        internal static let instanceForbidden: Swift::Set<Swift::String> = [
            "SQL", "Schema", "Store", "HTML", "Site", "API", "Remote", "MCP", "Feature", "SwiftUI", "Intents", "App", "Server",
        ]

        package static let leaf: Swift::Set<Swift::String> = ["SwiftUI", "Intents", "App", "Server"]

        package static let heavy: Swift::Set<Swift::String> = [
            "SQLite", "Postgres", "PostgreSQL", "GRDB", "AppKit", "UIKit", "WebKit", "CloudKit",
        ]

        package static let retired: Swift::Set<Swift::String> = ["Live", "Core"]

        package static let leaves: Swift::Set<Swift::String> = ["app", "server", "film", "cli"]

        package static func isLeaf(_ manifest: Lint.Seam.Manifest) -> Swift::Bool {
            manifest.nested || manifest.packages.contains { $0.path == ".." || $0.path == "../" }
        }

        package static func product(of manifest: Lint.Seam.Manifest) -> Swift::String? {
            guard let name = manifest.name else { return nil }
            if case (let code, let product)? = instance(of: manifest) {
                let spelled = code.count <= 3 ? code.uppercased() : code.prefix(1).uppercased() + code.dropFirst()
                return spelled + " " + words(of: product).joined(separator: " ")
            }
            var words = words(of: name)
            while words.count > 1, let last = words.last, leaves.contains(last.lowercased()) { words.removeLast() }
            guard !words.isEmpty else { return nil }
            return words.joined(separator: " ")
        }

        static func words(of name: Swift::String) -> [Swift::String] {
            var words = name.split(whereSeparator: { $0 == "-" || $0 == "." || $0 == "_" }).map(Swift::String.init)
            if words.first == "swift" { words.removeFirst() }
            return words.map { $0.prefix(1).uppercased() + $0.dropFirst() }
        }

        package static func instance(of manifest: Lint.Seam.Manifest) -> (code: Swift::String, product: Swift::String)? {
            let identities = Swift::Set(manifest.packages.map(\.identity))
            let names = [manifest.name].compactMap(\.self) + manifest.packages.filter { $0.path != nil }.map(\.identity)
            for name in names {
                guard let dot = name.firstIndex(of: ".") else { continue }
                let product = Swift::String(name[name.index(after: dot)...])
                if identities.contains(product), dot != name.startIndex { return (Swift::String(name[..<dot]), product) }
            }
            return nil
        }

        package static func isHost(_ manifest: Lint.Seam.Manifest) -> Swift::Bool {
            manifest.name?.hasSuffix("-host") == true
        }

        package static func role(of target: Swift::String, product root: Swift::String) -> Swift::String? {
            let head = target.prefix(root.count)
            let code = root.prefix { $0 != " " }
            guard head.lowercased() == root.lowercased(), !code.allSatisfy(\.isUppercase) || head.hasPrefix(code)
            else { return nil }
            let rest = target.dropFirst(root.count)
            if rest.isEmpty { return "" }
            guard rest.first == " " else { return nil }
            return Swift::String(rest.dropFirst())
        }

        package static func isFeature(_ role: Swift::String) -> Swift::Bool { role == "Feature" || role.hasSuffix(" Feature") }

        package static func isView(_ role: Swift::String) -> Swift::Bool { role == "SwiftUI" || role.hasSuffix(" SwiftUI") }

        package static func isAdapter(_ role: Swift::String) -> Swift::Bool {
            !role.isEmpty && !root.contains(role) && !leaf.contains(role) && !isFeature(role) && !isView(role)
        }
    }

    extension Lint.Seam.Role {

        package static let forbidden: [Swift::String] = [
            "Test Support", "Store", "Feature", "SwiftUI", "SQL", "Schema", "SQLite", "Live", "App", "Server",
            "HTML", "Site", "MCP", "Command", "Dependency", "Intents", "PostgreSQL", "Postgres", "GRDB", "WebKit",
            "CloudKit", "AppKit", "UIKit",
        ]

        package static func isStateLibrary(_ module: Swift::String) -> Swift::Bool {
            module.hasPrefix("ComposableArchitecture") || module.hasPrefix("Interface_ComposableArchitecture")
        }

        package static let libraries: Swift::Set<Swift::String> = ["rule-codes", "rule-forks", "rule-interfaces"]

        package static func isLibrary(_ identity: Swift::String, in manifest: Lint.Seam.Manifest) -> Swift::Bool {
            if identity.hasPrefix("swift-") { return true }
            guard let url = manifest.packages.first(where: { $0.identity == identity })?.url else { return false }
            let parts = url.description.split(separator: "/").map(Swift::String.init)
            guard let host = parts.firstIndex(where: { $0.hasSuffix("github.com") }), host + 1 < parts.count else {
                return false
            }
            return libraries.contains(parts[host + 1].lowercased())
        }
    }

    extension Lint.Seam.Role {
        package static let products: Swift::Set<Swift::String> = [
            "coenttb", "rule-law", "rule-codes", "rule-forks", "rule-interfaces",
        ]

        package static func owner(of url: Git::Git.Remote.Location) -> Swift::String? {
            let parts = url.description.split(separator: "/").map(Swift::String.init)
            guard let host = parts.firstIndex(where: { $0.hasSuffix("github.com") }), host + 1 < parts.count else {
                return nil
            }
            return parts[host + 1].lowercased()
        }
    }

    extension Lint.Seam.Role {
        package static func code(of identity: Swift::String) -> Swift::String? {
            guard let dot = identity.firstIndex(of: ".") else { return nil }
            let code = identity[..<dot]
            let rest = identity[identity.index(after: dot)...]
            guard (2...3).contains(code.count), code.allSatisfy({ ("a"..."z").contains($0) }), !rest.isEmpty else {
                return nil
            }
            return Swift::String(code)
        }
    }
#endif
