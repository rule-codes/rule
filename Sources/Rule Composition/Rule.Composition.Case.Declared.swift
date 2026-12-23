#if Command
    package import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Composition.Case {
        package static func cases(in texts: [Swift.String]) -> [Self] {
            var classes: [Swift.String: Declared] = [:]
            var extended: [Swift.String: [Test]] = [:]
            for text in texts {
                Self.read(Parser.parse(source: text).statements, conditions: [], classes: &classes, extended: &extended)
            }
            var cases: [Self] = []
            for (name, declared) in classes where declared.eligible && Self.inherits(name, in: classes, seen: []) {
                var tests: [Swift.String: Test] = [:]
                var current: Swift.String? = name
                var inherited: [Swift.String] = []
                var seen: Swift.Set<Swift.String> = []
                while let type = current, let found = classes[type], seen.insert(type).inserted {
                    for test in found.tests + extended[type, default: []] where tests[test.name] == nil {
                        tests[test.name] = .init(name: test.name, isAsync: test.isAsync, conditions: inherited + test.conditions)
                    }
                    current = found.superclass
                    if let superclass = found.superclass, let next = classes[superclass] { inherited += next.conditions }
                }
                guard !tests.isEmpty else { continue }
                cases.append(
                    .init(name: name, conditions: declared.conditions, tests: tests.values.sorted { $0.name < $1.name })
                )
            }
            return cases.sorted { $0.name < $1.name }
        }

        struct Declared {
            var superclass: Swift.String?
            var conditions: [Swift.String]
            var eligible: Swift.Bool
            var tests: [Test]
        }

        static let roots: Swift.Set<Swift.String> = ["XCTestCase", "XCTest.XCTestCase", "XCTest::XCTestCase"]

        static func inherits(_ name: Swift.String, in classes: [Swift.String: Declared], seen: Swift.Set<Swift.String>) -> Swift.Bool {
            guard let superclass = classes[name]?.superclass, !seen.contains(name) else { return false }
            return roots.contains(superclass) || inherits(superclass, in: classes, seen: seen.union([name]))
        }

        static func clauses(of block: IfConfigDeclSyntax) -> [(clause: IfConfigClauseSyntax, conditions: [Swift.String])] {
            var earlier: [Swift.String] = []
            var clauses: [(clause: IfConfigClauseSyntax, conditions: [Swift.String])] = []
            for clause in block.clauses {
                var conditions = earlier
                if let condition = clause.condition {
                    let text = condition.trimmedDescription.split(whereSeparator: \.isNewline).joined(separator: " ")
                    conditions.append("(\(text))")
                    earlier.append("!(\(text))")
                }
                clauses.append((clause, conditions))
            }
            return clauses
        }

        static func read(
            _ statements: CodeBlockItemListSyntax,
            conditions: [Swift.String],
            classes: inout [Swift.String: Declared],
            extended: inout [Swift.String: [Test]]
        ) {
            for statement in statements {
                if let block = statement.item.as(IfConfigDeclSyntax.self) {
                    for (clause, inner) in clauses(of: block) {
                        guard let elements = clause.elements?.as(CodeBlockItemListSyntax.self) else { continue }
                        read(elements, conditions: conditions + inner, classes: &classes, extended: &extended)
                    }
                } else if let declaration = statement.item.as(ClassDeclSyntax.self) {
                    let name = declaration.name.text
                    let eligible = declaration.genericParameterClause == nil && !hidden(declaration.modifiers)
                    classes[name] = .init(
                        superclass: declaration.inheritanceClause?.inheritedTypes.first?.type.trimmedDescription,
                        conditions: conditions,
                        eligible: eligible,
                        tests: tests(in: declaration.memberBlock.members, conditions: [])
                    )
                } else if let declaration = statement.item.as(ExtensionDeclSyntax.self) {
                    let name = declaration.extendedType.trimmedDescription
                    extended[name, default: []] += tests(in: declaration.memberBlock.members, conditions: conditions)
                }
            }
        }

        static func tests(in members: MemberBlockItemListSyntax, conditions: [Swift.String]) -> [Test] {
            var tests: [Test] = []
            for member in members {
                if let block = member.decl.as(IfConfigDeclSyntax.self) {
                    for (clause, inner) in clauses(of: block) {
                        guard let elements = clause.elements?.as(MemberBlockItemListSyntax.self) else { continue }
                        tests += self.tests(in: elements, conditions: conditions + inner)
                    }
                } else if let function = member.decl.as(FunctionDeclSyntax.self) {
                    let name = function.name.text
                    guard name.hasPrefix("test"),
                        function.genericParameterClause == nil,
                        function.signature.parameterClause.parameters.isEmpty,
                        function.signature.returnClause == nil,
                        !hidden(function.modifiers),
                        !function.modifiers.contains(where: { ["static", "class"].contains($0.name.text) })
                    else { continue }
                    let isAsync = function.signature.effectSpecifiers?.asyncSpecifier != nil
                    tests.append(.init(name: name, isAsync: isAsync, conditions: conditions))
                }
            }
            return tests
        }

        static func hidden(_ modifiers: DeclModifierListSyntax) -> Swift.Bool {
            modifiers.contains { ["private", "fileprivate"].contains($0.name.text) }
        }
    }
#endif
