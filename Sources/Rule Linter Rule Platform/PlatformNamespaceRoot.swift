public import Lint
internal import Lint_Rule_Scope
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {
    public static let `compound platform namespace root` = Lint.Rule(.`compound platform namespace root`) { source in
        PlatformNamespaceRoot.found(in: source.tree)
    }
}

internal let platformNamespaceRootKernelKeywords: [Swift::String] = [
    "Kernel", "Kqueue", "Epoll", "IOCP", "IoUring", "EventNotification",
]

internal func platformNamespaceRootIsCompoundPlatformName(_ name: Swift::String) -> Swift::Bool {
    for prefix in platformPlatformTokens {
        guard name.hasPrefix(prefix) else { continue }
        let suffix = String(name.dropFirst(prefix.count))
        for keyword in platformNamespaceRootKernelKeywords {
            if suffix.hasPrefix(keyword) {
                return true
            }
        }
    }
    for keyword in platformNamespaceRootKernelKeywords where keyword != "Kernel" {
        if name.hasPrefix(keyword) && name.count > keyword.count {
            let suffix = String(name.dropFirst(keyword.count))
            if let first = suffix.first, first.isUppercase {
                return true
            }
        }
    }
    return false
}

internal enum PlatformNamespaceRoot {}

extension PlatformNamespaceRoot {
    internal static func found(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
        var matches: [Lint.Rule.Site] = []
        Lint.Syntax.walk(in: tree) { node in
            guard let name = typeName(node), Lint.Syntax.Scope.isTopLevel(node),
                platformNamespaceRootIsCompoundPlatformName(name.text)
            else { return .visitChildren }
            matches.append(Lint.Rule.Site(name))
            return .visitChildren
        }
        return matches
    }

    private static func typeName(_ node: Syntax) -> TokenSyntax? {
        if let node = node.as(EnumDeclSyntax.self) { return node.name }
        if let node = node.as(StructDeclSyntax.self) { return node.name }
        if let node = node.as(ClassDeclSyntax.self) { return node.name }
        if let node = node.as(ActorDeclSyntax.self) { return node.name }
        return nil
    }
}
