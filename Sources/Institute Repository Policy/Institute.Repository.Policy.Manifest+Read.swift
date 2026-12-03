public import Institute_Model
import Package_Manager

extension Institute.Repository.Policy.Manifest {
    /// Reads the root manifests at `root`, and the manifests of the package's graph: its path dependencies, followed
    /// through their own manifests, and every checkout under `.build/checkouts`. An unreadable root is a refusal; a
    /// manifest that is listed but unreadable contributes nothing, as does a missing `Package.resolved`.
    public static func read(at root: Swift.String) throws(Error) -> Self {
        guard let documents = Self.documents(in: root, named: "") else {
            throw .unreadableRoot(root)
        }
        var graph: [Document] = []
        var visited: Swift.Set<Swift.String> = [""]
        var pending = Self.paths(in: documents, from: "")
        let checkouts = root + "/.build/checkouts"
        for name in (Institute.Repository.Policy.names(at: checkouts) ?? []).sorted()
        where Institute.Repository.Policy.isDirectory(at: checkouts + "/" + name) {
            pending.append(".build/checkouts/" + name)
        }
        while let directory = pending.first {
            pending.removeFirst()
            guard visited.insert(directory).inserted, visited.count < 4096,
                let found = Self.documents(in: root + "/" + directory, named: directory + "/")
            else { continue }
            graph += found
            if !directory.hasPrefix(".build/") { pending += Self.paths(in: found, from: directory) }
        }
        return Self(
            documents: documents,
            resolved: Institute.Repository.Policy.text(at: root + "/Package.resolved"),
            graph: graph
        )
    }

    /// The root manifests in `directory`, each named `prefix` and its file name, or `nil` when the directory cannot
    /// be listed.
    private static func documents(in directory: Swift.String, named prefix: Swift.String) -> [Document]? {
        guard let names = Institute.Repository.Policy.names(at: directory) else { return nil }
        return names.filter(Package.Manifest.Identity.Conflict.isRootManifest).sorted()
            .compactMap { name -> Document? in
                Institute.Repository.Policy.text(at: directory + "/" + name)
                    .map { Document(name: prefix + name, source: $0) }
            }
    }

    /// The directories `documents`' path dependencies name, relative to the root, from a package at `directory`.
    private static func paths(in documents: [Document], from directory: Swift.String) -> [Swift.String] {
        var paths: [Swift.String] = []
        for document in documents {
            let code = Package.Manifest.Source.code(in: document.source)
            for clause in Package.Manifest.Clause.all(in: code) {
                guard let path = clause.declaredPath, !path.hasPrefix("/") else { continue }
                paths.append(Self.joined(directory, path))
            }
        }
        return paths
    }

    /// `relative` resolved against `directory`, both relative to the root, with `.` and `..` folded.
    private static func joined(_ directory: Swift.String, _ relative: Swift.String) -> Swift.String {
        var components = directory.split(separator: "/").map(Swift.String.init)
        for component in relative.split(separator: "/").map(Swift.String.init) {
            switch component {
            case ".": continue
            case "..":
                if let last = components.last, last != ".." { components.removeLast() } else { components.append("..") }
            default: components.append(component)
            }
        }
        return components.joined(separator: "/")
    }
}
