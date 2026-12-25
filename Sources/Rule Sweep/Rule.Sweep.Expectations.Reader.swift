#if Command
    import Git
    import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Sweep.Expectations {
        static func tests(in text: Swift.String, file: Git::Git.Path) -> [Test] {
            let tree = Parser.parse(source: text)
            let reader = Reader(tree: tree, file: file)
            reader.walk(tree)
            return reader.tests
        }

        final class Reader: SyntaxVisitor {
            let converter: SourceLocationConverter
            let file: Git::Git.Path
            var tests: [Test] = []
            var modules: Swift.Set<Swift.String> = []

            init(tree: SourceFileSyntax, file: Git::Git.Path) {
                converter = SourceLocationConverter(fileName: file.rawValue, tree: tree)
                self.file = file
                super.init(viewMode: .sourceAccurate)
            }

            override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
                if let module = node.path.first { modules.insert(Words.plain(module.name.text)) }
                return .skipChildren
            }

            override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
                let attribute = node.attributes.lazy.compactMap { $0.as(AttributeSyntax.self) }
                    .first { $0.attributeName.trimmedDescription.split(separator: ".").last == "Test" }
                let body = Body(converter: converter)
                if let block = node.body { body.walk(block) }
                body.walk(node.signature.parameterClause)
                var arguments: [Check] = []
                var disabled: Swift.Int?
                if case .argumentList(let list) = attribute?.arguments {
                    var isArgument = false
                    for argument in list {
                        if let label = argument.label { isArgument = label.text == "arguments" }
                        if isArgument {
                            let elements = argument.expression.as(ArrayExprSyntax.self)?.elements.map(\.expression) ?? [argument.expression]
                            arguments += elements.map(self.argument)
                        } else if Words()(argument.expression).contains(.name("disabled")) {
                            disabled = line(argument)
                        }
                    }
                }
                let words = (node.body.map { Words()($0) } ?? []) + arguments.flatMap(\.words)
                let names = Swift.Set(words.compactMap(\.name))
                tests.append(
                    Test(
                        name: Words.plain(node.name.text),
                        file: file,
                        line: line(node),
                        isTest: attribute != nil,
                        modules: modules,
                        words: words,
                        names: names,
                        locals: body.locals,
                        literals: Swift.Set(words.filter(\.isLiteral)),
                        reach: names,
                        checks: body.checks,
                        arguments: arguments,
                        disabled: disabled,
                        known: body.known
                    )
                )
                return .skipChildren
            }

            func argument(_ expression: ExprSyntax) -> Check {
                let words = Words(isShort: true)
                let parts = expression.as(TupleExprSyntax.self)?.elements.map { words($0.expression) } ?? []
                return Check(
                    line: line(expression),
                    relation: .argument,
                    subject: parts.count > 1 ? parts.dropLast().flatMap { $0 } : words(expression),
                    expected: parts.count > 1 ? parts.last ?? [] : [],
                    tolerance: nil,
                    written: words(expression)
                )
            }

            func line(_ node: some SyntaxProtocol) -> Swift.Int {
                converter.location(for: node.positionAfterSkippingLeadingTrivia).line
            }
        }
    }
#endif
