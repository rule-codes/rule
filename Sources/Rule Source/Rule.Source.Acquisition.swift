#if Command
    import Environment
    import File_System
    package import Rule
    import Rule_Source_Policy
    package import Source_Profile
    import Thread

    extension Rule.Source {
        package struct Acquisition: Sendable {
            let process: Rule::Rule.Source.Engine.Process
            let search: [Swift.String]

            package init(process: Rule::Rule.Source.Engine.Process) {
                self.init(
                    process: process,
                    search: (Environment.read("PATH") ?? "").split(separator: ":").map(Swift.String.init)
                )
            }

            init(process: Rule::Rule.Source.Engine.Process, search: [Swift.String]) {
                self.process = process
                self.search = search
            }
        }
    }

    extension Rule.Source.Acquisition {
        func snapshot(
            executable path: Swift.String,
            name: Swift.String,
            into directory: File.Directory
        ) throws(Rule.Error) -> (
            file: File,
            digest: Rule::Rule.Source.Profile.Digest
        ) {
            let source: File
            do throws(File.Path.Error) { source = File(try .init(path)) } catch {
                throw .configuration("invalid local source tool path")
            }
            guard source.stat.isFile, !source.stat.isSymlink else {
                throw .configuration("local source tool is not a regular file")
            }
            #if !os(Windows)
                let sourcePermissions: File.System.Metadata.Permissions
                do throws(Kernel.File.Stats.Error) { sourcePermissions = try source.stat.permissions } catch {
                    throw .filesystem("cannot inspect local source tool permissions: \(error)")
                }
                guard
                    sourcePermissions.contains(.owner.execute)
                        || sourcePermissions.contains(.group.execute)
                        || sourcePermissions.contains(.other.execute)
                else {
                    throw .configuration("local source tool is not executable")
                }
            #endif

            let digest = try Rule.Source.Application.digest(file: source.description)
            let destination = directory[
                file: try Self.component("\(name)-local-\(digest.hex)")
            ]
            if destination.stat.isFile,
                try Rule.Source.Application.digest(file: destination.description) == digest
            {
                try Self.permissions(executable: true, file: destination)
                return (destination, digest)
            }

            do throws(File.System.Create.Directory.Error) {
                try File.System.Create.Directory.create(at: directory.path, intermediates: true ? .created : .required)
            } catch {
                throw .filesystem("cannot create source asset directory \(directory): \(error)")
            }
            let stagingPath: File.Path
            do throws(File.Path.Temporary.Error) {
                stagingPath = try File.Path.Temporary.sibling(
                    of: destination.path,
                    prefix: ".source-local-linter-",
                    suffix: ".staging"
                )
            } catch {
                throw .filesystem("cannot allocate local source tool staging path: \(error)")
            }
            let staging = File(stagingPath)
            defer {
                do throws(File.System.Delete.Error) {
                    if staging.stat.exists { try staging.delete() }
                } catch {}
            }
            do throws(File.System.Copy.Error) {
                try File.System.Copy.copy(from: source.path, to: staging.path)
            } catch {
                throw .filesystem("cannot snapshot local source tool: \(error)")
            }
            let copied = try Rule.Source.Application.hash(file: staging.description)
            guard copied == digest else {
                throw .configuration("local source tool changed while being snapshotted")
            }
            try Self.permissions(executable: true, file: staging)
            do throws(File.System.Move.Error) {
                try File.System.Move.move(
                    from: staging.path,
                    to: destination.path,
                    options: .init(overwrite: true)
                )
            } catch {
                throw .filesystem("cannot publish local source tool snapshot: \(error)")
            }
            return (destination, digest)
        }

        func acquire(
            _ asset: Rule.Source.Policy.Asset,
            executable: Swift.Bool,
            xcodeApplication: Swift.String? = nil,
            into directory: File.Directory
        ) async throws(Rule.Error) -> File {
            let component = try Self.component(asset.name)
            let destination = directory[file: component]
            if case .toolchain(let release, let distribution, let executable) = asset.origin {
                guard xcodeApplication == nil else {
                    throw .configuration("Xcode selection supplied for a toolchain source asset")
                }
                return try locate(
                    asset,
                    release: release,
                    distribution: distribution,
                    executable: executable
                )
            }
            let reuse =
                switch asset.origin {
                case .xcode, .toolchain: false
                case .release, .releaseArchive: xcodeApplication == nil
                }
            if reuse, destination.stat.isFile,
                try Rule.Source.Application.digest(file: destination.description) == asset.digest
            {
                try Self.permissions(executable: executable, file: destination)
                return destination
            }

            do throws(File.System.Create.Directory.Error) {
                try File.System.Create.Directory.create(at: directory.path, intermediates: true ? .created : .required)
            } catch {
                throw .filesystem("cannot create source asset directory \(directory): \(error)")
            }
            let stagingPath: File.Path
            do throws(File.Path.Temporary.Error) {
                stagingPath = try File.Path.Temporary.sibling(
                    of: destination.path,
                    prefix: ".source-asset-",
                    suffix: ".staging"
                )
            } catch {
                throw .filesystem("cannot allocate source asset staging path: \(error)")
            }
            let staging = File(stagingPath)
            defer {
                do throws(File.System.Delete.Error) {
                    if staging.stat.exists { try staging.delete() }
                } catch {}
            }

            switch asset.origin {
            case .release(let base):
                guard xcodeApplication == nil else {
                    throw .configuration("Xcode selection supplied for a release source asset")
                }
                try await download(asset: asset, base: base, to: staging, under: directory)

            case .releaseArchive(let base, let archive, let digest, let member):
                guard xcodeApplication == nil else {
                    throw .configuration("Xcode selection supplied for an archive source asset")
                }
                try await extract(
                    asset: asset,
                    base: base,
                    archive: archive,
                    archiveDigest: digest,
                    member: member,
                    to: staging,
                    under: directory
                )

            case .xcode(let application, let version, let relativePath):
                try await copyXcode(
                    application: xcodeApplication ?? application,
                    version: version,
                    relativePath: relativePath,
                    to: staging,
                    under: directory
                )

            case .toolchain:
                throw .configuration("a toolchain source asset is run in place, not staged")
            }
            let actual = try Rule.Source.Application.hash(file: staging.description)
            guard actual == asset.digest else {
                throw .configuration(
                    "source asset \(asset.name) hashes to \(actual.hex), expected \(asset.digest.hex)"
                )
            }
            try Self.permissions(executable: executable, file: staging)
            do throws(File.System.Move.Error) {
                try File.System.Move.move(
                    from: staging.path,
                    to: destination.path,
                    options: .init(overwrite: true)
                )
            } catch {
                throw .filesystem("cannot publish verified source asset \(destination): \(error)")
            }
            return destination
        }
    }

    extension Rule.Source.Acquisition {
        func locate(
            _ asset: Rule.Source.Policy.Asset,
            release: Swift.String,
            distribution: Swift.String,
            executable: Swift.String
        ) throws(Rule.Error) -> File {
            let component = try Self.component(executable)
            let pinned = "the source policy pins \(asset.digest.hex), the \(executable) of \(release) for \(distribution) from swift.org"
            for entry in search {
                let directory: File.Path
                do throws(File.Path.Error) { directory = try .init(entry) } catch { continue }
                guard directory.isAbsolute else { continue }
                let candidate = File.Directory(directory)[file: component]
                guard candidate.stat.isFile else { continue }
                let resolved: File
                do throws(File.System.Canonical.Error) {
                    resolved = File(try File.System.Canonical.resolve(candidate.path))
                } catch {
                    throw .filesystem("cannot resolve \(candidate): \(error)")
                }
                let actual = try Rule.Source.Application.digest(file: resolved.description)
                guard actual == asset.digest else {
                    throw .configuration(
                        "\(executable) on PATH at \(resolved) hashes to \(actual.hex); \(pinned). "
                            + "Install that toolchain and put its usr/bin first on PATH."
                    )
                }
                return resolved
            }
            throw .configuration(
                "no \(executable) on PATH; \(pinned). Install that toolchain and put its usr/bin on PATH."
            )
        }

        static func unarchive(
            _ archive: Swift.String,
            member: Swift.String,
            into directory: Swift.String
        ) -> (executable: Swift.String, arguments: [Swift.String]) {
            #if os(macOS)
                ("/usr/bin/ditto", ["-x", "-k", archive, directory])
            #else
                ("/usr/bin/unzip", ["-q", "-o", archive, member, "-d", directory])
            #endif
        }

        private func extract(
            asset: Rule.Source.Policy.Asset,
            base: Swift.String,
            archive: Swift.String,
            archiveDigest: Rule::Rule.Source.Profile.Digest,
            member: Swift.String,
            to destination: File,
            under directory: File.Directory
        ) async throws(Rule.Error) {
            guard !archive.isEmpty, !archive.contains("/"), !member.isEmpty, !member.contains("/")
            else { throw .configuration("source archive identity is not canonical") }
            let temporaryPath: File.Path
            do throws(File.Path.Temporary.Error) {
                temporaryPath = try File.Path.Temporary.sibling(
                    of: destination.path,
                    prefix: ".source-archive-",
                    suffix: ".staged"
                )
            } catch { throw .filesystem("cannot allocate source archive directory: \(error)") }
            let temporary = File.Directory(temporaryPath)
            do throws(Either<Thread::Thread.Pool.Error, File.System.Create.Directory.Error>) {
                try await temporary.create.recursive(on: .shared)
            } catch {
                throw .filesystem("cannot create source archive directory: \(error)")
            }
            defer {
                do throws(File.System.Delete.Error) {
                    if temporary.stat.exists { try temporary.delete.recursive() }
                } catch {}
            }
            let archiveFile = temporary[file: try Self.component(archive)]
            let archiveAsset = Rule.Source.Policy.Asset(
                name: archive,
                digest: archiveDigest,
                origin: .release(base: base)
            )
            try await download(asset: archiveAsset, base: base, to: archiveFile, under: directory)
            let actualArchive = try Rule.Source.Application.digest(file: archiveFile.description)
            guard actualArchive == archiveDigest else {
                throw .configuration(
                    "source archive \(archive) hashes to \(actualArchive.hex), expected \(archiveDigest.hex)"
                )
            }
            let extracted = temporary[directory: File.Path.Component(unchecked: "contents")]
            do throws(Either<Thread::Thread.Pool.Error, File.System.Create.Directory.Error>) {
                try await extracted.create.recursive(on: .shared)
            } catch {
                throw .filesystem("cannot create source archive extraction directory: \(error)")
            }
            let unarchive = Self.unarchive(archiveFile.description, member: member, into: extracted.description)
            let result = await process.run(
                unarchive.executable,
                unarchive.arguments,
                directory.description,
                [:]
            )
            let source = extracted[file: try Self.component(member)]
            guard result.status == 0, source.stat.isFile else {
                throw .process("cannot extract source asset \(asset.name): \(result.diagnostics)")
            }
            do throws(File.System.Copy.Error) {
                try File.System.Copy.copy(from: source.path, to: destination.path)
            } catch {
                throw .filesystem("cannot stage source archive member \(member): \(error)")
            }
        }

        private func download(
            asset: Rule.Source.Policy.Asset,
            base: Swift.String,
            to destination: File,
            under directory: File.Directory
        ) async throws(Rule.Error) {
            guard base.hasPrefix("https://"), !base.hasSuffix("/") else {
                throw .configuration("source asset release origin is not canonical: \(base)")
            }
            let result = await process.run(
                "/usr/bin/curl",
                [
                    "--fail", "--silent", "--show-error", "--location", "--retry", "10",
                    "--retry-max-time", "600", "--output", destination.description, "\(base)/\(asset.name)",
                ],
                directory.description,
                [:]
            )
            guard result.status == 0, destination.stat.isFile else {
                throw .process(
                    "cannot acquire source asset \(asset.name): \(result.diagnostics)"
                )
            }
        }

        private func copyXcode(
            application: Swift.String,
            version: Swift.String,
            relativePath: Swift.String,
            to destination: File,
            under directory: File.Directory
        ) async throws(Rule.Error) {
            guard application.hasPrefix("/Applications/"), application.hasSuffix(".app"),
                !relativePath.hasPrefix("/"), !relativePath.split(separator: "/").contains("..")
            else { throw .configuration("invalid pinned Xcode source asset path") }
            let plist = "\(application)/Contents/version.plist"
            let observed = try await readPlist(
                key: "CFBundleShortVersionString",
                plist: plist,
                under: directory
            )
            guard observed == version else {
                throw .configuration(
                    "pinned Xcode identity mismatch for CFBundleShortVersionString: expected \(version), observed \(observed)"
                )
            }
            let source: File
            do throws(File.Path.Error) {
                source = File(try File.Path(application) / File.Path(relativePath))
            } catch { throw .configuration("invalid pinned Xcode source asset: \(error)") }
            guard source.stat.isFile else {
                throw .configuration("pinned Xcode source asset is missing: \(source)")
            }
            do throws(File.System.Copy.Error) {
                try File.System.Copy.copy(from: source.path, to: destination.path)
            } catch {
                throw .filesystem("cannot stage pinned Xcode source asset \(source): \(error)")
            }
        }

        func application(
            for asset: Rule.Source.Policy.Asset,
            given: Swift.String?,
            in folder: Swift.String = "/Applications",
            under directory: File.Directory
        ) async throws(Rule.Error) -> Swift.String? {
            guard case .xcode(let pinned, _, let relativePath) = asset.origin, given == nil else { return given }
            if Self.isFile("\(pinned)/\(relativePath)") { return nil }
            let listing = await process.run("/bin/ls", ["-1", folder], directory.description, [:])
            guard listing.status == 0 else { return nil }
            for name in listing.output.split(separator: "\n") where name.hasPrefix("Xcode") && name.hasSuffix(".app") {
                let candidate = "\(folder)/\(name)"
                let file = "\(candidate)/\(relativePath)"
                guard Self.isFile(file) else { continue }
                if try Rule.Source.Application.digest(file: file) == asset.digest { return candidate }
            }
            return nil
        }

        private static func isFile(_ path: Swift.String) -> Swift.Bool {
            let file: File.Path
            do { file = try File.Path(path) } catch { return false }
            return File(file).stat.isFile
        }

        func observedXcodeBuild(
            of asset: Rule.Source.Policy.Asset,
            xcodeApplication: Swift.String? = nil,
            under directory: File.Directory
        ) async throws(Rule.Error) -> Swift.String? {
            guard case .xcode(let application, _, _) = asset.origin else { return nil }
            return try await readPlist(
                key: "ProductBuildVersion",
                plist: "\(xcodeApplication ?? application)/Contents/version.plist",
                under: directory
            )
        }

        private func readPlist(
            key: Swift.String,
            plist: Swift.String,
            under directory: File.Directory
        ) async throws(Rule.Error) -> Swift.String {
            let result = await process.run(
                "/usr/bin/plutil",
                ["-extract", key, "raw", "-o", "-", plist],
                directory.description,
                [:]
            )
            guard result.status == 0 else {
                throw .configuration(
                    "cannot read pinned Xcode identity \(key): plutil exited \(result.status): \(result.diagnostics)"
                )
            }
            let values = result.output.split(whereSeparator: \.isWhitespace)
            guard values.count == 1 else {
                throw .configuration(
                    "cannot read pinned Xcode identity \(key): expected one value, observed \(values.count)"
                )
            }
            return Swift.String(values[0])
        }

        private static func component(
            _ name: Swift.String
        ) throws(Rule.Error)
            -> File.Path.Component
        {
            guard !name.isEmpty, !name.contains("/"), name != ".", name != ".." else {
                throw .configuration("invalid source asset name \(name)")
            }
            do throws(File.Path.Component.Error) { return try .init(name) } catch {
                throw .configuration("invalid source asset name \(name): \(error)")
            }
        }

        private static func permissions(executable: Swift.Bool, file: File) throws(Rule.Error) {
            let permissions: File.System.Metadata.Permissions = executable ? .executable : .default.file
            do throws(File.System.Metadata.Permissions.Error) {
                try File.System.Metadata.Permissions.set(permissions, at: file.path)
            } catch { throw .filesystem("cannot set source asset permissions for \(file): \(error)") }
        }
    }
#endif
