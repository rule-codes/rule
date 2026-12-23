#if Command
    internal import SwiftSyntax

    internal struct `Testing Checked Build`: Swift.Sendable, Swift.Equatable {
        let platform: Swift::String
        let defaultsOnly: Swift::Bool
        let release: Swift::Bool
    }

    extension `Testing Checked Build` {
        static let all: [Self] = [
            .init(platform: "Linux", defaultsOnly: false, release: false),
            .init(platform: "macOS", defaultsOnly: false, release: false),
            .init(platform: "Linux", defaultsOnly: false, release: true),
            .init(platform: "Linux", defaultsOnly: true, release: false),
            .init(platform: "Windows", defaultsOnly: false, release: false),
        ]

        static let platforms: Swift::Set<Swift::String> = ["Linux", "macOS", "Windows"]

        private static let modules: [Swift::String: Swift::Set<Swift::String>] = [
            "Linux": ["Glibc", "Foundation", "FoundationEssentials", "Dispatch", "XCTest", "Testing"],
            "macOS": ["Darwin", "Foundation", "FoundationEssentials", "Dispatch", "ObjectiveC", "AppKit", "CoreFoundation", "XCTest", "Testing"],
            "Windows": ["WinSDK", "ucrt", "CRT", "Foundation", "FoundationEssentials", "Dispatch", "XCTest", "Testing"],
        ]

        private static let platformModules: Swift::Set<Swift::String> = [
            "Glibc", "Darwin", "ObjectiveC", "AppKit", "WinSDK", "ucrt", "CRT", "UIKit", "WatchKit", "Musl", "Android",
            "Bionic", "WASILibc",
        ]

        func meets(
            _ condition: ExprSyntax,
            declared: Swift::Set<Swift::String>,
            defaults: Swift::Set<Swift::String>
        ) -> Swift::Bool? {
            if let literal = condition.as(BooleanLiteralExprSyntax.self) { return literal.literal.tokenKind == .keyword(.true) }
            if let tuple = condition.as(TupleExprSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first {
                return meets(only.expression, declared: declared, defaults: defaults)
            }
            if let prefix = condition.as(PrefixOperatorExprSyntax.self), prefix.operator.text == "!" {
                return meets(prefix.expression, declared: declared, defaults: defaults).map { !$0 }
            }
            if let infix = condition.as(InfixOperatorExprSyntax.self), let operation = infix.operator.as(BinaryOperatorExprSyntax.self) {
                let left = meets(infix.leftOperand, declared: declared, defaults: defaults)
                let right = meets(infix.rightOperand, declared: declared, defaults: defaults)
                switch operation.operator.text {
                case "&&": return Self.and(left, right)
                case "||": return Self.or(left, right)
                default: return nil
                }
            }
            if let sequence = condition.as(SequenceExprSyntax.self) {
                return meets(sequence: Swift::Array(sequence.elements), declared: declared, defaults: defaults)
            }
            if let reference = condition.as(DeclReferenceExprSyntax.self) {
                let name = reference.baseName.text
                if declared.contains(name) {
                    return !defaultsOnly || defaults.contains(name)
                }
                if name == "DEBUG" { return !release }
                return nil
            }
            if let call = condition.as(FunctionCallExprSyntax.self),
                let function = call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text,
                call.arguments.count == 1,
                let argument = call.arguments.first?.expression.trimmedDescription
            {
                switch function {
                case "os":
                    if argument == platform { return true }
                    return argument == "OSX" ? platform == "macOS" : false

                case "canImport":
                    if Self.modules[platform]?.contains(argument) == true { return true }
                    return Self.platformModules.contains(argument) ? false : nil

                case "targetEnvironment":
                    return false

                default:
                    return nil
                }
            }
            return nil
        }

        private func meets(
            sequence elements: [ExprSyntax],
            declared: Swift::Set<Swift::String>,
            defaults: Swift::Set<Swift::String>
        ) -> Swift::Bool? {
            var alternatives: [[ExprSyntax]] = []
            var current: [ExprSyntax] = []
            for element in elements {
                if let operation = element.as(BinaryOperatorExprSyntax.self) {
                    switch operation.operator.text {
                    case "||":
                        alternatives.append(current)
                        current = []

                    case "&&": continue
                    default: return nil
                    }
                } else {
                    current.append(element)
                }
            }
            alternatives.append(current)
            var result: Swift::Bool? = false
            for alternative in alternatives {
                var all: Swift::Bool? = true
                for term in alternative { all = Self.and(all, meets(term, declared: declared, defaults: defaults)) }
                result = Self.or(result, all)
            }
            return result
        }

        static func and(_ left: Swift::Bool?, _ right: Swift::Bool?) -> Swift::Bool? {
            if left == false || right == false { return false }
            if left == true, right == true { return true }
            return nil
        }

        static func or(_ left: Swift::Bool?, _ right: Swift::Bool?) -> Swift::Bool? {
            if left == true || right == true { return true }
            if left == false, right == false { return false }
            return nil
        }
    }
#endif
