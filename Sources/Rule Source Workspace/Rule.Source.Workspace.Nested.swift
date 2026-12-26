#if Command
    internal import Byte
    internal import File_System
    internal import Git
    internal import Rule
    internal import Rule_Manifest
    internal import SwiftParser

    extension Rule.Source.Workspace {
        struct Nested {
            private let folder: Git.Path
            private let targets: [Git.Path]?

            init(folder: Git.Path, manifest: [Byte], among files: [Git.Path]) {
                self.folder = folder
                let graph = Manifest.Graph(tree: Parser.parse(source: Swift.String(decoding: manifest.map(\.bitPattern), as: Swift.UTF8.self)))
                let shared = folder.isWithin("Sources") || folder.isWithin("Tests")
                guard shared, graph.unhandledSourceShape == nil else {
                    self.targets = nil
                    return
                }
                self.targets = graph.targets.compactMap { Self.place(of: $0, in: folder, among: files) }
            }
        }
    }

    extension Rule.Source.Workspace.Nested {
        func holds(_ file: Git.Path) -> Swift.Bool {
            guard file.isWithin(folder) else { return false }
            guard let targets else { return true }
            let inside = file.components.dropFirst(folder.components.count)
            let manifest = inside.count == 1 && inside.allSatisfy { $0 == "Package.swift" || $0.hasPrefix("Package@swift-") }
            return manifest || targets.contains { file.isWithin($0) }
        }

        private static func place(of target: Manifest.Graph.Target, in folder: Git.Path, among files: [Git.Path]) -> Git.Path? {
            guard let directory = target.directory else { return nil }
            let inside = directory.path.portable.split(separator: "/").filter { $0 != "." }
            guard !inside.isEmpty else { return folder }
            guard let place = Git.Path(rawValue: inside.joined(separator: "/")).map(folder.appending) else { return nil }
            guard target.path == nil, !files.contains(where: { $0.isWithin(place) }) else { return place }
            return Git.Path(rawValue: place.components.dropLast().joined(separator: "/"))
        }
    }
#endif
