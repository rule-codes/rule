#if Command
    internal import Git
    internal import File_System
    internal import Product_Macro
    package import Rule

    extension Rule.Composition.Workspace {
        @Memberwise
        package struct Group: Swift.Sendable, Swift.Equatable {
            package let name: Swift.String
            package let locations: [Swift.String]
        }
    }

    extension Rule.Composition.Workspace.Group {
        package static func groups(
            _ settings: Rule.Composition.Workspace.Settings,
            only: [Swift.String],
            root: Swift.String
        ) throws(Rule.Error) -> [Self] {
            if let last = settings.document.groups.last, !only.isEmpty {
                return [.init(name: last.name, locations: try packages(only, root: root))]
            }
            let omitted = Swift.Set(settings.document.omitted.map(\.path.rawValue))
            var groups: [Self] = []
            for group in settings.document.groups {
                var walked: [Swift.String] = []
                for folder in group.folders { walked += try repositories(under: try Rule.Composition.path(folder), root: root) }
                walked.sort { (name(of: $0), $0) < (name(of: $1), $1) }
                if group.isBeside {
                    let top = File.Directory(try Rule.Composition.path(root))
                    for entry in try entries(of: top).map(\.name).sorted() where try exists(below: root, "\(entry)/.git") {
                        walked.append(entry)
                    }
                }
                let locations = walked.filter { !omitted.contains($0) } + group.members
                groups.append(.init(name: group.name, locations: try packages(locations, root: root)))
            }
            return groups
        }

        private static func repositories(under folder: File.Path, root: Swift.String) throws(Rule.Error) -> [Swift.String] {
            let entries = try entries(of: File.Directory(try Rule.Composition.path("\(root)/\(folder)")))
            if entries.contains(where: { $0.name == ".git" }) { return ["\(folder)"] }
            var found: [Swift.String] = []
            for entry in entries where entry.isFolder && !entry.name.hasPrefix(".") {
                found += try repositories(under: try Rule.Composition.path("\(folder)/\(entry.name)"), root: root)
            }
            return found
        }

        private static func packages(_ locations: [Swift.String], root: Swift.String) throws(Rule.Error) -> [Swift.String] {
            var packages: [Swift.String] = []
            for location in locations where try exists(below: root, "\(location)/Package.swift") { packages.append(location) }
            return packages
        }

        private static func name(of location: Swift.String) -> Swift.String {
            location.split(separator: "/").last?.lowercased() ?? ""
        }

        private static func exists(below root: Swift.String, _ relative: Swift.String) throws(Rule.Error) -> Swift.Bool {
            File.System.Stat.exists(at: try Rule.Composition.path("\(root)/\(relative)"))
        }

        private static func entries(of directory: File.Directory) throws(Rule.Error) -> [(name: Swift.String, isFolder: Swift.Bool)] {
            do throws(File.Directory.Contents.Error) {
                return try File.Directory.Contents.list(at: directory).map { (Swift.String(lossy: $0.name), $0.type == .directory) }
            } catch {
                throw .filesystem("cannot list \(directory.path): \(error)")
            }
        }
    }
#endif
