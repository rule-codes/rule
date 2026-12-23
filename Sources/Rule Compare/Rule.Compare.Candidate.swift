#if Command
    package import Git
    package import Rule

    extension Rule.Compare {
        package struct Candidate: Sendable, Hashable {
            package let repository: Rule.Repository.Slug
            package let module: Swift.String
            package let kind: Swift.String
            package let name: Swift.String
            package let declaration: Swift.String
            package let depth: Swift.Int
            package let head: Git.Object.ID?

            package init(
                repository: Rule.Repository.Slug,
                module: Swift.String,
                kind: Swift.String,
                name: Swift.String,
                declaration: Swift.String,
                depth: Swift.Int = 0,
                head: Git.Object.ID? = nil
            ) {
                self.repository = repository
                self.module = module
                self.kind = kind
                self.name = name
                self.declaration = declaration
                self.depth = depth
                self.head = head
            }
        }
    }

    extension Rule.Compare.Candidate {
        static let callable: Swift.Set<Swift.String> = [
            "func", "func.op", "init", "method", "property", "subscript", "type.method", "type.property",
        ]

        package var isCallable: Swift.Bool { Self.callable.contains(kind) }

        package var path: [Swift.String] {
            Rule.Compare.Source.Visitor.path(Swift.String(name.prefix { $0 != "(" }))
        }

        package var labels: [Swift.String] {
            guard let open = name.firstIndex(of: "("), name.hasSuffix(")") else { return [] }
            return name[name.index(after: open)...].dropLast().split(separator: ":").map(Swift.String.init)
        }

        package var isShipped: Swift.Bool { !module.hasSuffix("_Test_Support") }

        package func names(_ words: [Swift.String]) -> Swift.Bool {
            let own = kind == "init" ? Swift.Array(path.dropLast().suffix(1)) + labels : Swift.Array(path.suffix(1))
            return Swift.Set(own.flatMap(Rule.Compare.Declaration.split)).isSuperset(of: words)
        }

        package var result: Swift.String {
            if kind == "init" { return Self.bare(path.dropLast().joined(separator: ".")) }
            if let arrow = declaration.ranges(of: "->").last {
                return Self.bare(Swift.String(declaration[arrow.upperBound...]))
            }
            guard kind.hasSuffix("property"), let colon = declaration.firstIndex(of: ":") else { return "" }
            return Self.bare(Swift.String(declaration[declaration.index(after: colon)...]))
        }

        package static func bare(_ type: Swift.String) -> Swift.String {
            var text = Swift.Substring(type.prefix { $0 != "{" })
            if let clause = text.firstRange(of: " where ") { text = text[..<clause.lowerBound] }
            while let first = text.first, first.isWhitespace { text = text.dropFirst() }
            while let last = text.last, last.isWhitespace || last == "?" || last == "!" { text = text.dropLast() }
            return Rule.Compare.Source.Visitor.path(Swift.String(text)).joined(separator: ".")
        }

        package func isCalled(by declaration: Rule.Compare.Declaration) -> Swift.Bool {
            guard let base = path.last else { return false }
            let references = declaration.references
            if kind.hasSuffix("property") { return references.members.contains(base) }
            let written = Swift.Set(labels)
            let owner = path.dropLast().last
            return references.calls.contains { call in
                guard call.name == base || (kind == "init" && call.name == owner) else { return false }
                return call.labels.allSatisfy { written.contains($0) }
            }
        }
    }
#endif
