#if Command
    internal import File_System
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftParser
    internal import SwiftSyntax

    internal func testingSuitePerFileRepair(_ source: borrowing Lint.Source.Parsed) -> Lint.Rule.Repair.Proposal {
        guard let test = Manifest.Test(source) else { return .unchanged }
        var merge = `Testing Suite Merge`(of: source.tree)
        guard !merge.outline.tests.isEmpty else { return .unchanged }
        let known = Swift::Set(source.index.imports.keys.map(\.portable))
        let home = testingSuiteHome(of: test, suites: merge.outline.suites, known: known)
        var before: [CodeBlockItemSyntax] = []
        var after: [CodeBlockItemSyntax] = []
        var isFound = false
        for statement in source.tree.statements {
            guard let taken = merge.takes(statement) else { return .unchanged }
            if taken { isFound = true } else if isFound { after.append(statement) } else { before.append(statement) }
        }
        guard isFound, let own = merge.suiteAttributes, let inherited = testingHostAttributes(merge, test: test, source: source),
            merge.isUnambiguous,
            !testingSuiteReadsHost(merge, index: source.index),
            !testingSuiteIsNamedElsewhere(merge, name: home.stem, test: test, source: source)
        else { return .unchanged }
        let attributes = inherited.filter { !own.contains($0) }.map { $0 + "\n" }.joined() + own
        let rewriter = TestingSuiteReferenceRewriter(dissolved: merge.dissolved, name: home.stem)
        func text(_ statement: CodeBlockItemSyntax) -> Swift::String { rewriter.rewrite(Syntax(statement)).description }
        var contents = before.map(text).joined()
        contents += (contents.isEmpty ? "" : "\n\n") + attributes + " struct `\(home.stem)` {"
        for member in merge.members {
            let written = rewriter.rewrite(Syntax(member.with(\.semicolon, nil))).description
            contents += written.first?.isNewline == true ? written : "\n    " + written
        }
        contents += "\n}" + after.map(text).joined() + "\n"
        guard !rewriter.isAmbiguous else { return .unchanged }
        var edits: [Lint.Rule.Repair.Edit<Path::Path, Swift::String>] = [.rewrite(path: source.path, contents: contents)]
        if home.path != ManifestPackageSources.relative(source) {
            guard let moved = try? Path::Path(validating: home.path) else { return .unchanged }
            edits.append(.move(from: source.path, to: moved))
        }
        return .edits(edits)
    }

    private func testingSuiteHome(
        of test: Manifest.Test,
        suites: [`Testing Outline`.Suite],
        known: Swift::Set<Swift::String>
    ) -> (stem: Swift::String, path: Swift::String) {
        func path(_ folders: [Swift::String], _ stem: Swift::String) -> Swift::String {
            ([test.base] + folders + [stem + ".swift"]).joined(separator: "/")
        }
        let sources = test.sources ?? []
        let stays = (test.stem, path(test.folders, test.stem))
        guard !sources.contains(where: { $0.stem == test.subject }) else { return stays }
        var subjects: Swift::Set<Swift::String> = []
        for suite in suites {
            for count in suite.names.indices {
                let name = suite.names.prefix(count + 1).joined(separator: ".")
                for ending in [" Tests", ".Test", ".Tests"] where name.hasSuffix(ending) {
                    subjects.insert(Swift::String(name.dropLast(ending.count)))
                }
            }
        }
        let homes = sources.filter { subjects.contains($0.stem) }
        guard homes.count == 1, let only = homes.first else { return stays }
        let moved = path(test.front ? test.folders : only.folders, only.stem + " Tests")
        return known.contains(moved) ? stays : (only.stem + " Tests", moved)
    }

    private func testingHostAttributes(
        _ merge: `Testing Suite Merge`,
        test: Manifest.Test,
        source: borrowing Lint.Source.Parsed
    ) -> [Swift::String]? {
        guard !merge.hosts.isEmpty, let root = Lint.Rule.Scope.File.root(of: source) else { return [] }
        let hosts = Swift::Set(merge.hosts.flatMap { host in host.indices.map { Swift::Array(host.prefix($0 + 1)) } })
        var inherited: [Swift::String] = []
        var hasTraits = false
        do {
            let directory = try File.Directory(validating: root + "/" + test.base)
            for path in Lint.Rule.Scope.File.sources(under: directory) {
                guard let text = Lint.Rule.Scope.File.text(at: path), hosts.contains(where: { text.contains($0.last ?? "") }) else { continue }
                Lint.Syntax.walk(in: Parser.parse(source: text)) { node in
                    if node.is(FunctionDeclSyntax.self) { return .skipChildren }
                    guard let type = `Testing Outline`.type(node),
                        hosts.contains(`Testing Outline`.names(of: node) + [Manifest.Test.plain(type.name.text)])
                    else { return .visitChildren }
                    for case .attribute(let attribute) in type.attributes {
                        if !["Suite", "Testing.Suite"].contains(attribute.attributeName.trimmedDescription) {
                            inherited.append(attribute.trimmedDescription)
                        } else if attribute.arguments != nil {
                            hasTraits = true
                        }
                    }
                    return .visitChildren
                }
            }
        } catch {
            return nil
        }
        return hasTraits ? nil : inherited
    }

    private func testingSuiteReadsHost(_ merge: `Testing Suite Merge`, index: Lint.Source.Index) -> Swift::Bool {
        var inherited: Swift::Set<Swift::String> = []
        for host in merge.hosts {
            for count in host.indices {
                let owner = host.prefix(count + 1).joined(separator: ".")
                inherited.formUnion(index.members[owner] ?? [])
                for type in index.kinds.keys where type.hasPrefix(owner + ".") {
                    inherited.formUnion(type.dropFirst(owner.count + 1).split(separator: ".").prefix(1).map(Swift::String.init))
                }
            }
        }
        guard !inherited.isEmpty else { return false }
        return merge.members.contains { member in
            let isRead = Lint.Syntax.contains(
                DeclReferenceExprSyntax.self,
                in: member,
                where: { reference in
                    reference.parent?.as(MemberAccessExprSyntax.self)?.declName.id != reference.id
                        && inherited.contains(reference.baseName.text)
                }
            )
            return isRead || Lint.Syntax.contains(IdentifierTypeSyntax.self, in: member, where: { inherited.contains($0.name.text) })
        }
    }

    private func testingSuiteIsNamedElsewhere(
        _ merge: `Testing Suite Merge`,
        name: Swift::String,
        test: Manifest.Test,
        source: borrowing Lint.Source.Parsed
    ) -> Swift::Bool {
        guard let root = Lint.Rule.Scope.File.root(of: source) else { return false }
        let own = root + "/" + ManifestPackageSources.relative(source)
        var names: Swift::Set<Swift::String> = ["`\(name)`"]
        for path in merge.dissolved where !merge.dissolved.contains(Swift::Array(path.dropLast())) {
            names.insert(path.map { $0.contains(" ") ? "`\($0)`" : $0 }.joined(separator: "."))
        }
        do {
            let directory = try File.Directory(validating: root + "/" + test.base)
            return Lint.Rule.Scope.File.sources(under: directory).contains { path in
                guard path != own, let text = Lint.Rule.Scope.File.text(at: path) else { return false }
                return names.contains { text.contains($0) }
            }
        } catch {
            return true
        }
    }
#endif
