import JSON
package import Rule

extension Rule.Readme {
    package struct Interface: Sendable, Hashable {
        package let sha: Swift.String
        package let modules: [Module]

        package init(sha: Swift.String, modules: [Module]) {
            self.sha = sha
            self.modules = modules
        }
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
        guard let modules = document["modules"].array else {
            throw .configuration("the interface record holds no modules array")
        }
        self.init(
            sha: Swift.String(document["sha"] as JSON?) ?? "",
            modules: modules.map { module in
                Module(
                    name: Swift.String(module["module"] as JSON?) ?? "",
                    symbols: (module["symbols"].array ?? []).map { symbol in
                        Symbol(kind: Swift.String(symbol["kind"] as JSON?) ?? "", name: Swift.String(symbol["name"] as JSON?) ?? "")
                    }
                )
            }
        )
    }

    package var protocols: [Swift.String] {
        modules.flatMap(\.symbols).filter { $0.kind == "protocol" }.map(\.name)
    }

    package static func location(of repository: Swift.String) -> Swift.String {
        "https://rule.codes/packages/\(repository)/interface.json"
    }
}
