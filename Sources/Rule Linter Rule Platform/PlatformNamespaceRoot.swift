public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `compound platform namespace root` = Lint.Rule(
        id: "compound platform namespace root",
        default: .warning,
        controls: [
            .init(
                id: "compound platform namespace root top level",
                source: "public enum LinuxKernel {}",
                path: "Sources/Platform Core/LinuxKernel.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "compound platform namespace root shared namespace",
                source: "public enum Kernel {}",
                path: "Sources/Platform Core/Kernel.swift",
                expectation: .clean
            ),
            .init(
                id: "compound platform namespace root nested boundary",
                source: "public enum Outer { public enum LinuxKernel {} }",
                path: "Sources/Platform Core/NestedLinuxKernel.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            PlatformNamespaceRoot.matches(
                in: source.tree,
                source: source.file,
                severity: severity,
                converter: source.converter
            )
        }
    )
}

@usableFromInline
internal let platformNamespaceRootMessage: Swift::String =
    "[compound platform namespace root] [PLAT-ARCH-003]: top-level "
    + "compound platform-prefix type (e.g., `LinuxKernel`, "
    + "`KqueueEventNotification`) fragments the kernel namespace. Extend "
    + "the shared `Kernel` namespace via `extension Kernel { ... }` so the "
    + "platform discriminator lives in the import, not the type name."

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
    internal static func matches(
        in tree: SourceFileSyntax,
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter
    ) -> [Diagnostic.Record] {
        var matches: [Diagnostic.Record] = []
        Lint.Syntax.walk(in: tree) { node in
            guard let name = typeName(node), Lint.Syntax.Scope.isTopLevel(node),
                platformNamespaceRootIsCompoundPlatformName(name.text)
            else { return .visitChildren }
            let location = converter.location(for: name.positionAfterSkippingLeadingTrivia)
            matches.append(
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.name.id,
                        filePath: source.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "compound platform namespace root",
                    message: platformNamespaceRootMessage
                )
            )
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
