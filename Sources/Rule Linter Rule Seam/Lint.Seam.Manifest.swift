#if Command
    package import Path
    package import Lint_Place
    package import SwiftSyntax

    extension Lint.Seam {

        package struct Manifest: Sendable {
            package var name: Swift::String?
            package var libraries: Swift::Set<Swift::String> = []
            package var executables: Swift::Set<Swift::String> = []
            package var paths: [Swift::String: Swift::String] = [:]
            package var tests: Swift::Set<Swift::String> = []
            package var dependencies: [Swift::String: [Dependency]] = [:]
            package var declarations: [Swift::String: Syntax] = [:]
            package var packages: [Package] = []
            package var unsupported: Swift::String?
            package var nested: Swift::Bool = false
            package var anchor: Syntax?
        }
    }

    extension Lint.Seam.Manifest {

        package static let name: Swift::String = "Package.swift"

        package static func prefix(of file: Path::Path) -> Swift::String? {
            let path = file.portable
            if path == name { return "" }
            guard path.hasSuffix("/" + name) else { return nil }
            return Swift::String(path.dropLast(name.count))
        }
    }

    extension Lint.Seam.Manifest {

        package static func read(_ tree: SourceFileSyntax, nested: Swift::Bool = false) -> Lint.Seam.Manifest {
            var manifest = Lint.Seam.Manifest.Visitor(in: tree).manifest
            manifest.nested = nested
            if tree.hasError { manifest.unsupported = "the manifest does not parse" }
            return manifest
        }

        package static func targets(of manifest: Lint.Seam.Manifest) -> Swift::Set<Swift::String> {
            manifest.libraries.union(manifest.executables)
        }

        package static func target(of file: Path::Path, in manifest: Lint.Seam.Manifest) -> Swift::String? {
            let path = file.portable
            let holders = targets(of: manifest).flatMap { target in
                [manifest.paths[target], "Sources/\(target)"].compactMap { directory -> (name: Swift::String, directory: Swift::String)? in
                    guard let directory, path.hasPrefix(directory + "/") else { return nil }
                    return (target, directory)
                }
            }
            return holders.max { $0.directory.count < $1.directory.count }?.name
        }

        package static func isCore(_ target: Swift::String, in manifest: Lint.Seam.Manifest) -> Swift::Bool {
            guard manifest.libraries.contains(target), !manifest.executables.contains(target) else { return false }
            let all = targets(of: manifest)
            if all.contains(target + " SQL") || all.contains(target + " Store") { return true }
            guard var own = manifest.name?.lowercased() else { return false }
            if own.hasPrefix("swift-") { own.removeFirst("swift-".count) }
            return target.lowercased() == own
        }

        package static func isPresentation(_ target: Swift::String, in manifest: Lint.Seam.Manifest) -> Swift::Bool {
            manifest.executables.contains(target) || [" Feature", " SwiftUI", " Command", " MCP"].contains { target.hasSuffix($0) }
        }
    }
#endif
