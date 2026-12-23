#if Command
    internal import File_System
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Synchronization

    internal struct `Testing Helpers`: Sendable {
        private var checks: [Swift::String: [Checks]] = [:]

        init(in tree: some SyntaxProtocol) {
            Lint.Syntax.walk(in: tree) { node in
                if let function = node.as(FunctionDeclSyntax.self), let body = function.body {
                    checks[TestingUncheckedTestVisitor.plain(function.name), default: []].append(Checks(in: body))
                } else if let initializer = node.as(InitializerDeclSyntax.self), let body = initializer.body,
                    let type = `Testing Outline`.names(of: node).last
                {
                    checks[type, default: []].append(Checks(in: body))
                }
                return .visitChildren
            }
        }
    }

    extension `Testing Helpers` {
        // SAFETY: guards a per-root table of test helpers shared by synchronous lint rule checks running in parallel.
        private static let cache = Mutex<[Swift::String: `Testing Helpers`]>([:])

        static func under(root: Swift::String) -> Self {
            if let hit = cache.withLock({ $0[root] }) { return hit }
            var helpers = Self(in: Parser.parse(source: ""))
            do {
                let directory = try File.Directory(validating: root + "/Tests")
                for path in Lint.Rule.Scope.File.sources(under: directory) {
                    guard let text = Lint.Rule.Scope.File.text(at: path) else { continue }
                    helpers.merge(Self(in: Parser.parse(source: text)))
                }
            } catch {}
            cache.withLock { $0[root] = helpers }
            return helpers
        }

        mutating func merge(_ other: Self) {
            checks.merge(other.checks) { $0 + $1 }
        }

        var able: Swift::Set<Swift::String> {
            var able = Swift::Set(checks.filter { $0.value.contains(where: \.direct) }.keys)
            var grown = true
            while grown {
                grown = false
                for (name, bodies) in checks where !able.contains(name) {
                    if bodies.contains(where: { !able.isDisjoint(with: $0.called) }) {
                        able.insert(name)
                        grown = true
                    }
                }
            }
            return able
        }
    }
#endif
