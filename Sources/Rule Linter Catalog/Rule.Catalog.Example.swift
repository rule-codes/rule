#if Command
    package import Lint
    package import Lint_Place
    package import Rule

    extension Rule.Catalog {
        package struct Example: Sendable, Equatable {
            package let path: Lint.Source.Path
            package let source: Swift::String
            package let files: [Swift::String: Swift::String]
            package let facts: [Swift::String]

            package init(
                path: Lint.Source.Path,
                source: Swift::String,
                files: [Swift::String: Swift::String] = [:],
                facts: [Swift::String] = []
            ) {
                self.path = path
                self.source = source
                self.files = files
                self.facts = facts
            }
        }
    }

    extension Rule.Catalog.Example {
        package init(_ control: Lint.Rule.Control) {
            var facts: [Swift::String] = []
            switch control.license {
            case .unread: break
            case .absent: facts.append("no LICENSE file")

            case .text(let text):
                let first = text.split(separator: "\n", omittingEmptySubsequences: true).first.map { Swift::String($0) }
                facts.append("a LICENSE file that begins: \(first?.trimmingPrefix(while: \.isWhitespace) ?? "")")
            }
            if let repository = control.repository { facts.append("the repository \(repository.name), a \(repository.kind)") }
            facts += control.documents.sorted().map { "the document \($0)" }
            facts += control.packages.sorted().map { "the nested package \($0)" }
            self.init(path: control.path, source: control.source, files: Dictionary(uniqueKeysWithValues: control.files.map { ($0.key.underlying, $0.value) }), facts: facts)
        }

        package var kind: Rule.Source.Kind { Rule.Catalog.kind(of: path) }
    }
#endif
