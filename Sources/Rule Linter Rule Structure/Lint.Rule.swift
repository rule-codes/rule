#if Command
    internal import Path
    internal import Cardinal
    internal import File_System
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Lint_Rule_Structure
    internal import Rule
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `file name nested path` = Lint.Rule(
            .`file name nested path`,
            repair: { source in
                if structureIsEntryPointFile(source) { return .unchanged }
                guard let mismatch = structureFileNameNestedPathMismatch(of: source.path, tree: source.tree) else {
                    return .unchanged
                }
                guard structurePathNamesFile(mismatch.dottedPath) else { return .unchanged }
                return structureRename(source, to: mismatch.dottedPath)
            }
        ) { source in
            if Manifest.isUpstream(source.index.license) { return [] }
            let path = source.file.name.id
            guard path.hasPrefix("Sources/") || path.contains("/Sources/") else {
                return []
            }
            for excluded in ["Tests", "Experiments", "Examples"] {
                if path == excluded
                    || path.hasPrefix("\(excluded)/")
                    || path.contains("/\(excluded)/")
                {
                    return []
                }
            }
            if structureIsEntryPointFile(source) { return [] }
            let filename = path.lastIndex(of: "/").map { Swift::String(path[path.index(after: $0)...]) } ?? path
            guard let mismatch = structureFileNameNestedPathMismatch(of: source.address, tree: source.tree) else { return [] }
            return [
                Lint.Rule.Site(
                    at: mismatch.position,
                    case: "mismatch",
                    ["file": Swift::String(filename.dropLast(".swift".count)), "path": mismatch.dottedPath]
                )
            ]
        }
    }

    internal func structureFileNameNestedPathMismatch(
        of file: Path::Path,
        tree: SourceFileSyntax
    ) -> (dottedPath: Swift::String, position: AbsolutePosition)? {
        let path = file.portable
        let filename = path.split(separator: "/").last.map(Swift::String.init) ?? path
        guard filename.hasSuffix(".swift") else { return nil }
        let basename = structureBareName(Swift::String(filename.dropLast(".swift".count)))

        if basename.contains("+") || basename.contains(" where ") { return nil }

        let collector = Collector(tree)

        guard collector.primaryTypes.count == 1 else { return nil }
        let primary = collector.primaryTypes[0]

        let resolvedOwnPath = structureFileNameNestedPathResolve(primary.node)
        var dottedPath =
            primary.extensionPrefix.isEmpty
            ? resolvedOwnPath
            : "\(primary.extensionPrefix).\(resolvedOwnPath)"

        if let protocolDecl = primary.node.as(ProtocolDeclSyntax.self) {
            let protocolName = protocolDecl.name.text
            for extensionDecl in collector.topLevelExtensions {
                guard
                    let carrierPath = structureDottedName(
                        of: extensionDecl.extendedType
                    )
                else { continue }
                for member in extensionDecl.memberBlock.members {
                    guard let alias = member.decl.as(TypeAliasDeclSyntax.self) else { continue }
                    guard Lint.Syntax.Identifier.unescaped(alias.name.text) == "Protocol" else {
                        continue
                    }
                    guard
                        let aliasedName = structureDottedName(of: alias.initializer.value)
                    else { continue }
                    guard aliasedName == protocolName else { continue }
                    dottedPath = "\(carrierPath).Protocol"
                }
            }
        }

        dottedPath = Swift::String(dottedPath.filter { $0 != "`" })
        guard basename != dottedPath else { return nil }
        if basename.hasSuffix(".\(dottedPath)") { return nil }
        if dottedPath.split(separator: ".").contains(where: { $0.hasPrefix("__") }) { return nil }

        let wrappingPosition = primary.wrappingExtension?.position
        let others = collector.topLevelExtensions.filter { $0.position != wrappingPosition }
        if !others.isEmpty {
            let allDiscriminated = others.allSatisfy { extensionDecl in
                let hasConformance =
                    extensionDecl.inheritanceClause.map { !$0.inheritedTypes.isEmpty } ?? false
                let hasWhere = extensionDecl.genericWhereClause != nil
                let staysWithType =
                    !hasWhere && structureIsStdlibOnlyConformanceExtension(extensionDecl)
                return (hasConformance || hasWhere) && !staysWithType
            }
            if allDiscriminated { return nil }
        }

        return (dottedPath, primary.namePosition)
    }

    private func structureFileNameNestedPathResolve(_ node: DeclSyntax) -> Swift::String {
        guard let enumDecl = node.as(EnumDeclSyntax.self) else {
            return Lint.Scope.Declaration.type(node)?.name.text ?? ""
        }
        var nestedTypes: [DeclSyntax] = []
        for member in enumDecl.memberBlock.members {
            if member.decl.is(EnumCaseDeclSyntax.self) {
                return enumDecl.name.text
            }
            if member.decl.is(TypeAliasDeclSyntax.self) { continue }
            if Lint.Scope.Declaration.type(member.decl) != nil {
                nestedTypes.append(member.decl)
                continue
            }
            return enumDecl.name.text
        }
        guard nestedTypes.count == 1 else {
            return enumDecl.name.text
        }
        return "\(enumDecl.name.text).\(structureFileNameNestedPathResolve(nestedTypes[0]))"
    }

    internal func isPrimary(_ decl: DeclSyntax) -> Swift::Bool {
        if let classDecl = decl.as(ClassDeclSyntax.self) {
            return !structureExtendsVisitorFamily(classDecl.inheritanceClause)
        }
        return Lint.Scope.Declaration.type(decl) != nil
    }

    internal func position(of node: DeclSyntax) -> AbsolutePosition {
        (Lint.Scope.Declaration.type(node)?.name).map(\.positionAfterSkippingLeadingTrivia) ?? node.positionAfterSkippingLeadingTrivia
    }

    extension Lint.Rule {

        public static let `forbidden license header` = Lint.Rule(
            .`forbidden license header`,
            default: .error,
            repair: { source in
                switch Lint.License.Header.recognize(in: source.tree.description) {
                case .absent:
                    .unchanged

                case .complete(let header):
                    if let contents = header.removing(from: source.tree.description) {
                        .edits([.rewrite(path: source.path, contents: contents)])
                    } else {
                        .refused(.ambiguousRepair("recognized header could not be removed"))
                    }

                case .refused(let refusal):
                    .refused(.ambiguousRepair("ambiguous leading license block: \(refusal)"))
                }
            }
        ) { source in
            switch Lint.License.Header.recognize(in: source.tree.description) {
            case .absent:
                []

            case .complete(let header):
                [
                    Lint.Rule.Site(
                        at: source.converter.position(ofLine: Swift::Int(clamping: header.start) + 1, column: 1),
                        case: "header"
                    )
                ]

            case .refused(let refusal):
                [
                    Lint.Rule.Site(
                        at: source.converter.position(ofLine: 1, column: 1),
                        case: "ambiguous",
                        ["refusal": "\(refusal)"]
                    )
                ]
            }
        }
    }

    extension Lint.Rule {

        public static let `frozen caseless enum` = Lint.Rule(.`frozen caseless enum`) { source in
            Lint.Syntax.collect(EnumDeclSyntax.self, in: source.tree)
                .filter { !structureHasCase($0.memberBlock.members) }
                .compactMap { declaration in
                    declaration.attributes
                        .compactMap { $0.as(AttributeSyntax.self) }
                        .first { $0.attributeName.trimmedDescription == "frozen" }
                }
                .map { Lint.Rule.Site($0.atSign) }
        }
    }

    private func structureHasCase(_ members: MemberBlockItemListSyntax) -> Swift::Bool {
        members.contains { member in
            if member.decl.is(EnumCaseDeclSyntax.self) { return true }
            guard let condition = member.decl.as(IfConfigDeclSyntax.self) else { return false }
            return condition.clauses.contains { clause in
                guard case .decls(let nested) = clause.elements else { return false }
                return structureHasCase(nested)
            }
        }
    }

    extension Lint.Rule {

        public static let `suppression reason required` = Lint.Rule(.`suppression reason required`, default: .error) { source in
            reasonless(tree: source.tree, converter: source.converter).map { Lint.Rule.Site(at: $0) }
        }
    }

    private let suppressionReasonRequiredPrefixes = [
        "// swift-linter:disable:next ",
        "// swift-linter:disable:line ",
    ]

    internal func reasonless(
        tree: SourceFileSyntax,
        converter: SourceLocationConverter
    ) -> [AbsolutePosition] {
        var comments: [(text: Swift::String, position: AbsolutePosition, line: Swift::Int)] = []

        for token in tree.tokens(viewMode: .sourceAccurate) {
            suppressionReasonRequiredCollect(
                token.leadingTrivia,
                tokenStartPosition: token.position,
                converter: converter,
                into: &comments
            )
            suppressionReasonRequiredCollect(
                token.trailingTrivia,
                tokenStartPosition: token.endPositionBeforeTrailingTrivia,
                converter: converter,
                into: &comments
            )
        }

        var findings: [AbsolutePosition] = []
        let lines = tree.description.split(separator: "\n", omittingEmptySubsequences: false)

        for comment in comments
        where suppressionReasonRequiredPrefixes.contains(where: comment.text.hasPrefix) {
            guard let prefix = suppressionReasonRequiredPrefixes.first(where: comment.text.hasPrefix),
                comment.text.dropFirst(prefix.count).contains(where: { !$0.isWhitespace })
            else { continue }

            guard comment.line < lines.count else {
                findings.append(comment.position)
                continue
            }

            let continuation = lines[comment.line].drop(while: { $0 == " " || $0 == "\t" })
            let reasonPrefix = "// REASON:"
            guard continuation.hasPrefix(reasonPrefix),
                continuation.dropFirst(reasonPrefix.count).contains(where: { !$0.isWhitespace })
            else {
                findings.append(comment.position)
                continue
            }
        }
        return findings
    }

    private func suppressionReasonRequiredCollect(
        _ trivia: Trivia,
        tokenStartPosition: AbsolutePosition,
        converter: SourceLocationConverter,
        into comments: inout [(text: Swift::String, position: AbsolutePosition, line: Swift::Int)]
    ) {
        var cursor = tokenStartPosition
        for piece in trivia {
            let position = cursor
            defer { cursor = cursor.advanced(by: piece.sourceLength.utf8Length) }
            guard case .lineComment(let text) = piece else { continue }
            comments.append(
                (text, position, converter.location(for: position).line)
            )
        }
    }

    extension Lint.Rule {
        public static let `windows path name` = Lint.Rule(
            .`windows path name`,
            default: .error
        ) { source in
            let path = source.file.name.id
            guard let refusal = windowsPathNameRefusal(source.address) else { return [] }
            return [
                Lint.Rule.Site(at: AbsolutePosition(utf8Offset: 0), case: "refused", ["path": path, "refusal": "\(refusal)"])
            ]
        }
    }

    internal func windowsPathNameRefusal(_ file: Path::Path) -> Swift::String? {
        let path = file.portable
        let components = path.split(separator: "/", omittingEmptySubsequences: true)
        guard let root = components.firstIndex(where: { $0 == "Sources" || $0 == "Tests" }) else { return nil }
        for component in components[root...] {
            if let refusal = Rule::Rule.Repository.Name.refusal(component) { return refusal }
        }
        return nil
    }

    extension Lint.Rule {
        public static let `empty source file` = Lint.Rule(
            .`empty source file`,
            default: .error,
            repair: { source in
                guard structureEmptySourceFileApplies(source.address), structureIsEmptySource(source.tree),
                    structureEmptySourceFileDeletable(source)
                else {
                    return .unchanged
                }
                return .edits([.delete(path: source.path)])
            }
        ) { source in
            guard structureEmptySourceFileApplies(source.address), structureIsEmptySource(source.tree) else { return [] }
            return [Lint.Rule.Site(at: AbsolutePosition(utf8Offset: 0))]
        }
    }

    internal func structureEmptySourceFileDeletable(_ source: borrowing Lint.Source.Parsed) -> Swift::Bool {
        let own = source.path.portable
        let parts = own.split(separator: "/")
        guard parts.count > 2, let filename = parts.last else { return false }
        let target = parts.prefix(2)
        let siblings = source.index.imports.keys.contains { other in
            other.portable != own && other.portable.split(separator: "/").prefix(2).elementsEqual(target)
        }
        guard siblings else { return false }
        let absolute = source.file.name.id
        guard absolute.hasSuffix(own) else { return false }
        let root = Swift::String(absolute.dropLast(own.count))
        let file: File.Path
        do throws(File.Path.Error) { file = try File.Path(root + "Package.swift") } catch { return false }
        guard let manifest = structureFileText(at: file) else { return false }
        return !(manifest.contains("sources:") && manifest.contains(Swift::String(filename)))
    }

    internal func structureEmptySourceFileApplies(_ file: Path::Path) -> Swift::Bool {
        let path = file.portable
        return path.hasSuffix(".swift")
            && (path.hasPrefix("Sources/") || path.contains("/Sources/")
                || path.hasPrefix("Tests/") || path.contains("/Tests/"))
    }

    internal func structureIsEmptySource(_ tree: SourceFileSyntax) -> Swift::Bool {
        tree.statements.isEmpty
            && tree.endOfFileToken.leadingTrivia.allSatisfy { piece in
                switch piece {
                case .spaces, .tabs, .newlines, .carriageReturns, .carriageReturnLineFeeds, .formfeeds, .verticalTabs:
                    true

                default:
                    false
                }
            }
    }
#endif
