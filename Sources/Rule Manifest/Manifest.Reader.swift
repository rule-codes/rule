#if Manifest
    package import SwiftSyntax

    extension Manifest {

        package struct Reader {
            private let constants: [Swift::String: ExprSyntax]
            private let suffixes: [Swift::String: ExprSyntax]
            private let dependencies: [Swift::String: ExprSyntax]

            package init(of file: SourceFileSyntax) {
                let strings: Swift::Set<Swift::String> = ["String", "Swift.String"]
                self.constants = manifestAccessorBodies(in: file, extendedTypes: strings, static: true)
                self.suffixes = manifestAccessorBodies(in: file, extendedTypes: strings, static: false)
                self.dependencies = manifestAccessorBodies(in: file, extendedTypes: Self.dependency, static: true)
            }
        }
    }

    extension Manifest.Reader {

        private static let dependency: Swift::Set<Swift::String> = ["Target.Dependency", "PackageDescription.Target.Dependency"]

        package static func isDependency(_ node: FunctionCallExprSyntax) -> Swift::Bool {
            var current = node.parent
            while let candidate = current {
                if candidate.as(LabeledExprSyntax.self)?.label?.text == "dependencies" { return true }
                if let type = candidate.as(PatternBindingSyntax.self)?.typeAnnotation?.type {
                    let element = type.as(ArrayTypeSyntax.self)?.element ?? type
                    if dependency.contains(element.trimmedDescription) { return true }
                }
                if let declaration = candidate.as(ExtensionDeclSyntax.self) {
                    return dependency.contains(declaration.extendedType.trimmedDescription)
                }
                current = candidate.parent
            }
            return false
        }

        package func text(_ expression: ExprSyntax) -> Swift::String? {
            var ignored: Swift::String?
            return manifestResolvedString(
                expression,
                staticAccessors: constants,
                instanceAccessors: suffixes,
                unhandledSourceShape: &ignored
            )
        }

        package func dependency(_ expression: ExprSyntax) -> ExprSyntax {
            var visited: Swift::Set<Swift::String> = []
            var current = expression
            while let member = current.as(MemberAccessExprSyntax.self), member.base == nil,
                visited.insert(member.declName.baseName.text).inserted,
                let body = dependencies[member.declName.baseName.text]
            {
                current = body
            }
            return current
        }
    }
#endif
