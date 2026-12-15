internal import SwiftSyntax

internal final class TestingUntimedTestSignal: SyntaxVisitor {
    let helpers: Swift::Set<Swift::String>
    var found: Swift::String?
    var called: [Swift::String] = []

    init(helpers: Swift::Set<Swift::String>) {
        self.helpers = helpers
        super.init(viewMode: .sourceAccurate)
    }

    static let roots: Swift::Set<Swift::String> = [
        "Socket", "IO", "Process", "FileHandle", "FileManager", "Pipe", "URLSession",
    ]

    static let qualified: [Swift::String: Swift::Set<Swift::String>] = [
        "File": ["System", "Descriptor", "Handle", "Directory"],
        "Kernel": ["IO", "File", "Socket", "Process", "Descriptor", "Event", "Lock"],
        "Foundation": ["Process", "FileHandle", "FileManager", "Pipe", "URLSession"],
    ]

    static let free: Swift::Set<Swift::String> = [
        "socket", "connect", "accept", "bind", "listen", "open", "openat", "fopen", "popen", "fork", "vfork",
        "posix_spawn", "posix_spawnp", "recv", "recvfrom", "recvmsg", "send", "sendto", "sendmsg", "pipe",
        "read", "write", "pread", "pwrite", "waitpid", "mkfifo", "system", "sem_wait", "pthread_cond_wait",
        "pthread_join",
    ]

    static let awaited: Swift::Set<Swift::String> = ["read", "write", "accept", "connect", "receive", "send", "recv"]

    static func isValue(_ component: Swift::String) -> Swift::Bool {
        component.hasSuffix("Error")
            || [
                "Path", "Options", "Flags", "Mode", "Permission", "Permissions", "Configuration", "Kind", "Status",
                "Code", "Address", "Port", "Name", "Family", "Domain",
            ].contains(component)
    }

    static func isPrimitive(_ name: Swift::String) -> Swift::Bool {
        name.hasSuffix("Semaphore") || name.hasSuffix("Continuation") || name == "Condition"
            || ["DispatchGroup", "NSCondition", "NSConditionLock"].contains(name)
    }

    static func chain(_ expression: ExprSyntax) -> [Swift::String]? {
        if let reference = expression.as(DeclReferenceExprSyntax.self) {
            return [TestingUntimedTestVisitor.components(reference.baseName.text).joined(separator: ".")]
        }
        if let generic = expression.as(GenericSpecializationExprSyntax.self) {
            return chain(generic.expression)
        }
        if let member = expression.as(MemberAccessExprSyntax.self), let base = member.base, let prefix = chain(base) {
            return prefix + [member.declName.baseName.text]
        }
        return nil
    }

    private func note(_ text: Swift::String) {
        if found == nil { found = text }
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        let callee = node.calledExpression
        if let names = Self.chain(callee), let root = names.first {
            if names.count == 1 {
                if helpers.contains(root) {
                    called.append(root)
                } else if Self.free.contains(root) {
                    note("calls `\(root)(…)`")
                }
            } else if !names.contains(where: Self.isValue), names.last?.first?.isUppercase != true {
                let reaches = Self.roots.contains(root) || (Self.qualified[root]?.contains(names[1]) ?? false)
                if reaches { note("does I/O through `\(names.joined(separator: "."))`") }
            }
        }
        if let member = callee.as(MemberAccessExprSyntax.self) {
            let name = member.declName.baseName.text
            if name == "wait" {
                note("waits with `.wait(…)`")
            } else if Self.awaited.contains(name), Self.isAwaited(node) {
                note("awaits `.\(name)(…)`")
            }
        }
        return .visitChildren
    }

    override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind {
        if node.awaitKeyword != nil { note("iterates an asynchronous sequence with `for await`") }
        return .visitChildren
    }

    override func visit(_ token: TokenSyntax) -> SyntaxVisitorContinueKind {
        if case .identifier(let text) = token.tokenKind, Self.isPrimitive(text) {
            note("waits on `\(text)`")
        }
        return .visitChildren
    }

    static func isAwaited(_ node: FunctionCallExprSyntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            if candidate.is(AwaitExprSyntax.self) { return true }
            guard candidate.is(TryExprSyntax.self) || candidate.is(UnsafeExprSyntax.self) else { return false }
            current = candidate.parent
        }
        return false
    }
}
