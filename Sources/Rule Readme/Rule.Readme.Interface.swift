#if Command
    import JSON
    import Product_Macro
    package import Rule

    extension Rule.Readme {
        @Memberwise
        package struct Interface: Sendable, Hashable {
            package let sha: Swift.String
            package let modules: [Module]
        }
    }

    extension Rule.Readme.Interface {
        package init(json text: Swift.String) throws(Rule.Error) {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(text)
            } catch {
                throw .configuration("the interface record is not JSON: \(error)")
            }
            guard let symbols = document["symbols"].array else {
                throw .configuration("the interface record holds no symbols array")
            }
            var names: [Swift.String] = []
            var grouped: [Swift.String: [Symbol]] = [:]
            for symbol in symbols {
                let module = Swift.String(symbol["module"] as JSON?) ?? ""
                if grouped[module] == nil { names.append(module) }
                grouped[module, default: []].append(
                    Symbol(kind: Swift.String(symbol["kind"] as JSON?) ?? "", name: Swift.String(symbol["name"] as JSON?) ?? "")
                )
            }
            self.init(
                sha: Swift.String(document["head"] as JSON?) ?? "",
                modules: names.map { name in Module(name: name, symbols: grouped[name] ?? []) }
            )
        }

        package static func location(of repository: Swift.String) -> Swift.String {
            "https://rule.codes/packages/\(repository)/interface.json"
        }
    }
#endif
