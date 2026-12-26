#if Command
    internal import JSON
    package import Path
    package import Rule

    extension Rule.Trap {
        package final class Node {
            package let kind: Swift.String
            var texts: [Swift.String: Swift.String] = [:]
            var flags: Swift.Set<Swift.String> = []
            var numbers: [Swift.String: Swift.Int] = [:]
            var conforms: Swift.Set<Swift.String> = []
            var parts: [(key: Swift.String, node: Node)] = []

            init(kind: Swift.String) {
                self.kind = kind
            }
        }
    }

    extension Rule.Trap.Node {
        static var unread: Swift.Set<Swift.String> {
            [
                "conformances", "substitutions", "generic_signature", "implicit_self_decl", "function_ref", "requirement_signature",
                "inherits", "captures", "decl_context", "desugared_loop",
            ]
        }

        package static func read(_ text: Swift.String) throws(Rule.Error) -> Rule.Trap.Node {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(text)
            } catch {
                throw .unmeasured("the compiler's syntax tree is not JSON: \(error)")
            }
            return Self.of(document)
        }

        static func of(_ json: JSON) -> Rule.Trap.Node {
            var kind = ""
            let members = json.object ?? []
            for member in members where member.key == "_kind" {
                kind = Swift.String(member.value as JSON?) ?? ""
            }
            let node = Rule.Trap.Node(kind: kind)
            for (key, value) in members where key == "inherits" {
                for one in value["conformances"].array ?? [] { Swift.String(one["protocol"] as JSON?).map { _ = node.conforms.insert($0) } }
            }
            for (key, value) in members where key != "_kind" && !unread.contains(key) {
                node.take(value, as: key)
            }
            return node
        }

        private func take(_ value: JSON, as key: Swift.String) {
            if value.isObject {
                parts.append((key, Self.of(value)))
            } else if value.isArray {
                for element in value.array ?? [] {
                    take(element, as: key)
                }
            } else if value.isString {
                texts[key] = Swift.String(value as JSON?) ?? ""
            } else if value.isBool {
                if value.serialize() == "true" { flags.insert(key) }
            } else if value.isNumber {
                numbers[key] = Swift.Int(value.serialize())
            }
        }
    }

    extension Rule.Trap.Node {
        func replacing(_ type: (Swift.String) -> Swift.String?) -> Rule.Trap.Node {
            let node = Rule.Trap.Node(kind: kind)
            node.texts = texts
            node.flags = flags
            node.numbers = numbers
            node.conforms = conforms
            for key in ["type", "interface_type"] {
                if let known = texts[key].flatMap(type) { node.texts[key] = known }
            }
            node.parts = parts.map { ($0.key, $0.key == "range" ? $0.node : $0.node.replacing(type)) }
            return node
        }
    }

    extension Rule.Trap.Node {
        package var path: Path::Path? {
            texts["filename"].flatMap { Path::Path(checking: $0) }
        }

        subscript(_ key: Swift.String) -> Rule.Trap.Node? {
            parts.first { $0.key == key }?.node
        }

        func all(_ key: Swift.String) -> [Rule.Trap.Node] {
            parts.compactMap { $0.key == key ? $0.node : nil }
        }

        var children: [Rule.Trap.Node] {
            parts.map(\.node)
        }

        var start: Swift.Int? {
            self["range"]?.numbers["start"]
        }

        var end: Swift.Int? {
            self["range"]?.numbers["end"]
        }

        var expanded: Swift.Bool {
            self["range"]?.texts["buffer_id"] != nil
        }

        var implicit: Swift.Bool {
            flags.contains("implicit")
        }

        var type: Swift.String {
            texts["type"] ?? ""
        }

        var name: Swift.String {
            let base = self["name"]?["base_name"]
            return base?.texts["name"] ?? base?.texts["special"] ?? texts["base_name"] ?? ""
        }

        var reference: (name: Swift.String, usr: Swift.String)? {
            guard let decl = self["decl"] else { return nil }
            return (decl.texts["base_name"] ?? "", decl.texts["decl_usr"] ?? "")
        }
    }
#endif
