#if Manifest
    internal import File_System
    internal import Git
    internal import Path
    internal import Rule
    internal import Rule_Checkout
    internal import SwiftParser

    extension Manifest {
        struct Packages {
            let written: File.Path
            private var read: [File.Path: Manifest.Graph?] = [:]

            init(top: File.Path, folder: Git.Path?) {
                written = folder.flatMap { File.Path(checking: $0.description) }.map { (top / $0).normalized } ?? top
            }
        }
    }

    extension Manifest.Packages {
        mutating func graph(at folder: File.Path) -> Manifest.Graph? {
            if let known = read[folder] { return known }
            let graph = Self.text(at: folder / File.Path(stringLiteral: "Package.swift")).map { Manifest.Graph(tree: Parser.parse(source: $0)) }
            read[folder] = graph
            return graph
        }

        mutating func store(in graph: Manifest.Graph) -> Swift::Bool {
            var graphs = [graph]
            for dependency in graph.dependencies {
                if let path = dependency.path, let other = self.graph(at: (written / path).normalized) { graphs.append(other) }
            }
            return graphs.contains { $0.dependencies.contains { $0.identity == "sql" } }
        }

        mutating func facts(of name: Swift::String, in graph: Manifest.Graph) -> Rule.Checkout.Target? {
            guard let target = graph.target(named: name) else { return nil }
            var tested: Swift::String?
            let suffix = " Tests"
            if target.kind == .test, name.hasSuffix(suffix) {
                let subject = Swift::String(name.dropLast(suffix.count))
                if let found = graph.target(named: subject), found.kind != .test { tested = subject }
            }
            return .init(
                name: name,
                own: target.edges.compactMap { edge in
                    guard case .product(_, let package) = edge.reference else { return nil }
                    return package.lowercased()
                },
                reach: reach(of: name, in: graph),
                tested: tested
            )
        }

        mutating func reach(of name: Swift::String, in graph: Manifest.Graph) -> Swift::Set<Swift::String> {
            var reach: Swift::Set<Swift::String> = []
            var seen: Swift::Set<Swift::String> = []
            var stack: [(folder: File.Path, name: Swift::String)] = [(written, name)]
            while let next = stack.popLast() {
                guard seen.insert("\(next.folder)/\(next.name)").inserted,
                    let manifest = next.folder == written ? graph : self.graph(at: next.folder),
                    let target = manifest.target(named: next.name)
                else { continue }
                for edge in target.edges {
                    switch edge.reference {
                    case .target(let other):
                        stack.append((next.folder, other))

                    case .product(let product, let package):
                        let identity = package.lowercased()
                        reach.insert(identity)
                        guard let path = Self.path(of: identity, in: manifest) else { continue }
                        let folder = (next.folder / path).normalized
                        let targets = self.graph(at: folder)?.products.first { $0.name == product }?.targets ?? []
                        stack += targets.map { (folder, $0) }
                    }
                }
            }
            return reach
        }

        mutating func leaf(of graph: Manifest.Graph?, folder: Git.Path?) -> (leaf: Rule.Checkout.Leaf, inferred: Swift::Bool)? {
            guard let folder = folder?.description else { return graph == nil ? nil : (.root, false) }
            if Self.project(beside: written) { return (.app, false) }
            if folder.hasSuffix("-app") { return (.app, true) }
            guard let graph else { return folder.hasSuffix("-film") ? (.film, true) : nil }
            var all: Swift::Set<Swift::String> = []
            for target in graph.targets { all.formUnion(reach(of: target.name, in: graph)) }
            return (all.contains("film") || all.contains("motion") ? .film : .other, false)
        }

        private static func path(of identity: Swift::String, in manifest: Manifest.Graph) -> File.Path? {
            manifest.dependencies.first { $0.identity == identity || $0.name == identity }?.path
        }

        private static func project(beside folder: File.Path) -> Swift::Bool {
            do throws(File.Directory.Contents.Error) {
                return try File.Directory(folder).directories().contains { $0.path.portable.hasSuffix(".xcodeproj") }
            } catch {
                return false
            }
        }

        private static func text(at file: File.Path) -> Swift::String? {
            do {
                return try File.System.Read.Full.read(from: file) { span in
                    var bytes: [Swift::UInt8] = []
                    bytes.reserveCapacity(span.count)
                    for index in span.indices { bytes.append(span[index].bitPattern) }
                    return Swift::String(decoding: bytes, as: Swift::UTF8.self)
                }
            } catch {
                return nil
            }
        }
    }
#endif
