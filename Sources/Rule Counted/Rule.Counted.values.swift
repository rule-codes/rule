#if Command
    internal import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Counted {
        package static let values = "Tests/Allocations/Values.swift"

        package static func values(in text: Swift.String) -> [Swift.String: Swift.String] {
            final class Reader: SyntaxVisitor {
                var found: [Swift.String: Swift.String] = [:]

                override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
                    guard node.modifiers.contains(where: { $0.name.text == "static" }) else { return .skipChildren }
                    for binding in node.bindings {
                        guard let type = binding.typeAnnotation?.type.trimmedDescription, let value = binding.initializer?.value.trimmedDescription
                        else { continue }
                        if found[type] == nil { found[type] = value }
                    }
                    return .skipChildren
                }
            }
            let reader = Reader(viewMode: .sourceAccurate)
            reader.walk(Parser.parse(source: text))
            return reader.found
        }
    }
#endif
