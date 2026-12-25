#if Command
    package import JSON
    internal import Package
    internal import Tagged
    internal import Rule

    extension Rule.Sweep {
        package enum Embedded {
        }
    }

    extension Rule.Sweep.Embedded {
        package static func targets(of dump: JSON) -> [Swift.String] {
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
                        return package == "swift-syntax" || syntax(.init(_unchecked: Swift.String(name)))
                    }
                    if let named = dependency["byName"].array?.first {
                        let name = Swift.String(named)
                        return by[name] != nil ? links(name) : syntax(.init(_unchecked: name))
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

        package static func programs(of dump: JSON) -> [Swift.String] {
            (dump["targets"].array ?? []).compactMap { target in
                let name = Swift.String(target["name"])
                guard Swift.String(target["type"]) == "executable", program(name) else { return nil }
                return name
            }
        }

        package static func linking(info: JSON, exists: (Swift.String) -> Swift.Bool) -> [Swift.String] {
            let resource = Swift.String(info["paths"]["runtimeResourcePath"])
            let triple = Swift.String(info["target"]["triple"])
            guard !resource.isEmpty, !triple.isEmpty else { return [] }
            let directory = "\(resource)/embedded/\(triple)"
            let libraries = ["swiftEmbeddedPlatformMultiThreadedPOSIX", "swiftEmbeddedPlatformPOSIX"].filter { exists("\(directory)/lib\($0).a") }
            guard !libraries.isEmpty else { return [] }
            return ["-L", directory] + libraries.map { "-l\($0)" }
        }

        package static func program(_ name: Swift.String) -> Swift.Bool {
            name == "Embedded Tests" || name.hasSuffix(" Embedded Tests")
        }

        static func syntax(_ product: Package::Package.Product.Name) -> Swift.Bool {
            let exact: Swift.Set<Swift.String> = [
                "SwiftCompilerPlugin", "SwiftDiagnostics", "SwiftOperators", "SwiftBasicFormat", "SwiftIDEUtils",
                "SwiftRefactor", "SwiftLexicalLookup", "SwiftIfConfig", "SwiftWarningControl",
            ]
            return exact.contains(product.underlying) || product.underlying.hasPrefix("SwiftSyntax") || product.underlying.hasPrefix("SwiftParser")
        }

        package static func imports(test source: Swift.String) -> Swift.Bool {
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
#endif
