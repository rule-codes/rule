public import File_System
public import Institute_Model
import Package_Manager

extension Institute.Composition {
    /// Writes the composition into a directory, which it makes when it is not there.
    ///
    /// What an earlier run wrote there is written again: the root manifest, `Sources`, `Tests` and the members'
    /// packages. Everything else stays, so that the build directory serves the next build.
    ///
    /// - Throws: `.configuration` when the directory holds a `Package.swift` that this command did not write, or
    ///   when a member has the directory's name; `.filesystem` when a file cannot be read, written or linked.
    public func write(into directory: File.Directory) throws(Institute.Error) {
        let root = "\(directory.path)"
        let name = Swift.String(root.split(separator: "/").last ?? "")
        guard !name.isEmpty else {
            throw .configuration("\(root) has no name to give the package")
        }
        guard !members.contains(where: { "\($0.name)" == name.lowercased() }) else {
            throw .configuration(
                "the directory \(root) has the name of the member \(name.lowercased()); give the composition another name"
            )
        }
        let manifest = try Self.path("\(root)/Package.swift")
        if File(manifest).stat.isFile {
            guard try Self.text(at: manifest).contains(Self.mark) else {
                throw .configuration("\(manifest) was not written by this command; it is not written over")
            }
        }
        try Self.make(directory.path)
        for stale in [Self.packages, "Sources", "Tests"] {
            let path = try Self.path("\(root)/\(stale)")
            guard File.System.Stat.exists(at: path) else { continue }
            do throws(File.System.Delete.Error) {
                try File.System.Delete.delete(at: path, recursive: true)
            } catch {
                throw .filesystem("cannot remove \(path): \(error)")
            }
        }
        for member in members {
            let package = "\(root)/\(Self.packages)/\(member.name)"
            try Self.make(try Self.path(package))
            for entry in member.linked {
                try Self.link(at: "\(package)/\(entry)", to: "\(member.checkout.path)/\(entry)")
            }
            let twins = member.twins
            if !twins.isEmpty {
                try Self.make(try Self.path("\(package)/\(Self.testable)"))
            }
            for twin in twins {
                try Self.link(
                    at: "\(package)/\(Self.testable)/\(twin.name)",
                    to: "\(member.checkout.path)/\(twin.path?.string ?? "Sources/\(twin.name)")"
                )
            }
            let addition = addition(to: member)
            for manifest in member.manifests {
                let own = try Self.text(at: try Self.path("\(member.checkout.path)/\(manifest)"))
                try Self.write(own + addition, at: "\(package)/\(manifest)")
            }
            guard !member.tests.isEmpty else { continue }
            try Self.make(try Self.path("\(root)/Tests/\(member.name)"))
            try Self.write(
                "\(Self.mark)\n// The tests of \(member.name) are in the products this target depends on.\n",
                at: "\(root)/Tests/\(member.name)/\(member.name).swift"
            )
        }
        try Self.make(try Self.path("\(root)/Sources/\(Self.sources)"))
        try Self.write(
            "\(Self.mark)\n// The sources are in the products this target depends on.\n",
            at: "\(root)/Sources/\(Self.sources)/\(Self.sources).swift"
        )
        try Self.write(try self.manifest(name: .init(_unchecked: name)), at: "\(root)/Package.swift")
    }
}

extension Institute.Composition {
    static func path(_ text: Swift.String) throws(Institute.Error) -> File.Path {
        do throws(File.Path.Error) {
            return try File.Path(text)
        } catch {
            throw .filesystem("\(text) is not a path: \(error)")
        }
    }

    static func make(_ path: File.Path) throws(Institute.Error) {
        do throws(File.System.Create.Directory.Error) {
            try File.Directory(path).create.recursive()
        } catch {
            throw .filesystem("cannot create \(path): \(error)")
        }
    }

    static func link(at link: Swift.String, to target: Swift.String) throws(Institute.Error) {
        let from = try path(link)
        let destination = try path(target)
        do throws(File.System.Link.Symbolic.Error) {
            try File.System.Link.Symbolic.create(at: from, pointingTo: destination)
        } catch {
            throw .filesystem("cannot link \(link) to \(target): \(error)")
        }
    }

    static func write(_ text: Swift.String, at file: Swift.String) throws(Institute.Error) {
        let path = try path(file)
        do throws(File.System.Write.Atomic.Error) {
            try File(path).write.atomic(text)
        } catch {
            throw .filesystem("cannot write \(file): \(error)")
        }
    }

    static func text(at path: File.Path) throws(Institute.Error) -> Swift.String {
        do {
            return try File(path).read.full { bytes in
                var storage = [Byte]()
                storage.reserveCapacity(bytes.count)
                for index in bytes.indices {
                    storage.append(bytes[index])
                }
                return Swift.String(decoding: storage, as: Swift.UTF8.self)
            }
        } catch {
            throw .filesystem("cannot read \(path): \(error)")
        }
    }
}
