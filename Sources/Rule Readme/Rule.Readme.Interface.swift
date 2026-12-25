#if Command
    package import Git
    import JSON
    import Product_Macro
    package import Rule

    extension Rule.Readme {
        @Memberwise
        package struct Interface: Sendable, Hashable {
            package let sha: Git::Git.Object.ID?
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
            if let modules = document["modules"].array {
                self.init(
                    sha: Git::Git.Object.ID(rawValue: Swift.String(document["sha"] as JSON?) ?? ""),
                    modules: modules.map { module in
                        Module(
                            name: Swift.String(module["module"] as JSON?) ?? "",
                            symbols: (module["symbols"].array ?? []).map(Self.symbol)
                        )
                    }
                )
                return
            }
            guard let symbols = document["symbols"].array else {
                throw .configuration("the interface record holds no symbols array")
            }
            var names: [Swift.String] = []
            var grouped: [Swift.String: [Symbol]] = [:]
            for symbol in symbols {
                let module = Swift.String(symbol["module"] as JSON?) ?? ""
                if grouped[module] == nil { names.append(module) }
                grouped[module, default: []].append(Self.symbol(symbol))
            }
            self.init(
                sha: Git::Git.Object.ID(rawValue: Swift.String(document["head"] as JSON?) ?? ""),
                modules: names.map { name in Module(name: name, symbols: grouped[name] ?? []) }
            )
        }

        private static func symbol(_ record: JSON) -> Symbol {
            Symbol(kind: Swift.String(record["kind"] as JSON?) ?? "", name: Swift.String(record["name"] as JSON?) ?? "")
        }

        package static func location(of repository: Rule.Repository.Slug) -> Swift.String {
            "https://rule.codes/packages/\(repository)/interface.json"
        }
    }
#endif
