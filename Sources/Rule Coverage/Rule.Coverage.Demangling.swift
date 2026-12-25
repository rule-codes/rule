#if Command
    package import Rule

    extension Rule.Coverage {
        package struct Demangling: Sendable {
            let kind: Swift.Substring
            var children: [Self] = []
            var text: Swift.Substring = ""
        }
    }

    extension Rule.Coverage.Demangling {
        package static func exceptions(_ output: Swift.String) -> [Swift.String: Rule.Coverage.Exception] {
            var found: [Swift.String: Rule.Coverage.Exception] = [:]
            var symbol: Swift.Substring = ""
            var open: [Self] = []
            func close(to depth: Swift.Int) {
                while open.count > Swift.max(depth, 1) {
                    let last = open.removeLast()
                    open[open.count - 1].children.append(last)
                }
            }
            func finish() {
                close(to: 1)
                if let exception = open.first?.exception { found[Swift.String(symbol)] = exception }
                open = []
            }
            for line in output.split(separator: "\n") {
                if line.hasPrefix("Demangling for ") {
                    finish()
                    symbol = line.dropFirst("Demangling for ".count)
                    continue
                }
                let written = line.drop { $0 == " " }
                guard written.hasPrefix("kind=") else { continue }
                let depth = (line.count - written.count) / 2
                let fields = written.dropFirst("kind=".count)
                var node = Self(kind: fields.prefix { $0 != "," })
                if let text = fields.firstRange(of: "text=\"") { node.text = fields[text.upperBound...].dropLast() }
                if depth < open.count { close(to: depth) }
                if depth == 0 { open = [node] } else { open.append(node) }
            }
            finish()
            return found
        }

        private var exception: Rule.Coverage.Exception? {
            if let own = signature { return own }
            for child in children where child.kind != "Type" {
                if let outer = child.exception { return outer }
            }
            return nil
        }

        private var signature: Rule.Coverage.Exception? {
            guard let type = children.first(where: { $0.kind == "Type" }) else { return nil }
            switch kind {
            case "Variable":
                return type.never ? .returnsNever : nil

            case "Function", "ExplicitClosure", "ImplicitClosure", "Subscript", "Allocator", "Constructor":
                guard let function = type.function else { return nil }
                if function.children.contains(where: { $0.kind == "ReturnType" && $0.children.contains(where: \.never) }) {
                    return .returnsNever
                }
                let parameters = function.children.first { $0.kind == "ArgumentTuple" }?.children.first?.unwrapped
                guard let parameters else { return nil }
                if kind == "ImplicitClosure", parameters.unboundedRange { return .unboundedSlice }
                if parameters.never { return .takesNever }
                let elements = parameters.children.first?.kind == "Tuple" ? parameters.children[0].children : []
                return elements.contains { $0.children.contains(where: \.never) } ? .takesNever : nil

            default:
                return nil
            }
        }

        private var function: Self? {
            if kind.hasSuffix("FunctionType") { return self }
            if kind == "DependentGenericType" { return children.last?.function }
            return kind == "Type" ? children.first?.function : nil
        }

        private var unwrapped: Self {
            guard kind == "Type", let inner = children.first,
                ["Owned", "Shared", "InOut", "Sending", "Isolated"].contains(inner.kind),
                let wrapped = inner.children.first
            else { return self }
            return Self(kind: "Type", children: [wrapped.kind == "Type" ? wrapped.children.first ?? wrapped : wrapped])
        }

        private var never: Swift.Bool { standard("Never") }

        private var unboundedRange: Swift.Bool { standard("UnboundedRange_") }

        private func standard(_ name: Swift.Substring) -> Swift.Bool {
            guard kind == "Type", let type = unwrapped.children.first, type.kind == "Enum" else { return false }
            return type.children.map(\.text) == ["Swift", name]
        }
    }
#endif
