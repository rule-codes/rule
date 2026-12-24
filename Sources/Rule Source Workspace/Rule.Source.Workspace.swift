#if Command
    internal import Byte
    package import File_System
    package import Git
    package import Git_Client
    internal import NIST_FIPS_180_4
    internal import Package_Manager_Model
    package import Rule
    internal import Rule_Source_Policy
    package import Source_Measurement

    extension Rule.Source {
        package enum Workspace {}
    }

    extension Rule.Source.Workspace {
        package static func repository(remote: Swift.String) -> Rule::Rule.Repository.Slug? {
            var path = Swift.Substring(remote)
            var hosted = false
            if let scheme = path.firstRange(of: "://") {
                path = path[scheme.upperBound...]
                hosted = true
            }
            while path.hasSuffix("/") { path = path.dropLast() }
            if path.hasSuffix(".git") { path = path.dropLast(4) }
            let segments = path.split(whereSeparator: { $0 == "/" || $0 == ":" })
            guard segments.count >= (hosted ? 3 : 2) else { return nil }
            return Rule::Rule.Repository.Slug(segments.suffix(2).joined(separator: "/"))
        }
    }

    extension Rule.Source.Workspace {
        package static func subject(
            repository: Rule::Rule.Repository.Slug,
            revision: Swift.String,
            root: Swift.String,
            using git: Git.Client = .init()
        ) throws(Rule::Rule.Error) -> Rule::Rule.Source.Subject {
            let directory: File.Path
            do throws(File.Path.Error) {
                directory = try File.Path(root)
            } catch {
                throw .filesystem("cannot bind source package (repository): \(error)")
            }
            let head: Swift.String
            let dirty: Swift.Bool
            do throws(Git.Client.Error) {
                head = try git.head(at: directory).description
                dirty = try !git.status(at: directory).isEmpty
            } catch {
                throw .filesystem("cannot bind source package (repository): \(error)")
            }
            guard head == revision else {
                throw .configuration("source package HEAD is \(head), expected \(revision)")
            }
            guard !dirty else {
                throw .configuration("source package has changes outside revision \(revision)")
            }
            return try subject(identity: "\(repository)@\(revision)", root: root, using: git)
        }

        package static func subject(
            identity: Swift.String,
            root: Swift.String,
            using git: Git.Client = .init()
        ) throws(Rule::Rule.Error) -> Rule::Rule.Source.Subject {
            let directory: File.Path
            do throws(File.Path.Error) {
                directory = try File.Path(root)
            } catch {
                throw .filesystem("cannot enumerate Git paths for \(identity): \(error)")
            }
            let paths: [Swift.String]
            do throws(Git.Client.Error) { paths = try git.paths(at: directory) } catch {
                throw .filesystem("cannot enumerate Git paths for \(identity): \(error)")
            }
            let present = paths.filter { path in
                let parsed: File.Path
                do throws(File.Path.Error) { parsed = try File.Path(path) } catch { return true }
                let stat = File(directory / parsed).stat
                return stat.isFile || stat.isSymlink
            }
            return try subject(identity: identity, root: File.Directory(directory), paths: present)
        }

        package static func subject(
            identity: Swift.String,
            root: File.Directory,
            paths: [Swift.String]
        ) throws(Rule::Rule.Error) -> Rule::Rule.Source.Subject {
            let rootPath = root.path.description
            guard root[file: File.Path.Component(unchecked: "Package.swift")].stat.isFile else {
                throw .configuration("source member manifest is missing at \(rootPath)")
            }
            let rootCanonical: File.Path
            do throws(File.System.Canonical.Error) {
                rootCanonical = try File.System.Canonical.resolve(root.path)
            } catch { throw .filesystem("cannot canonicalize source root \(rootPath): \(error)") }

            var sources: [Git.Path] = []
            var packages: [[Swift.Substring]] = []
            for path in paths where path.hasSuffix(".swift") {
                guard valid(path), let tracked = Git.Path(rawValue: path) else {
                    throw .configuration("invalid source artifact path \(path)")
                }
                sources.append(tracked)
                if path != "Package.swift", path.hasSuffix("/Package.swift"),
                    try Package.Manifest.recognizes(bytes(of: path, under: root))
                {
                    packages.append(Array(path.split(separator: "/").dropLast()))
                }
            }
            var candidates: Swift.Set<Git.Path> = ["Package.swift"]
            let upstream = repository(of: identity).map { "\($0.owner)" == Rule::Rule.forks } ?? false
            for path in sources
            where !packages.contains(where: { path.components.starts(with: $0) })
                && !(upstream && path.isWithin("Tests"))
            {
                candidates.insert(path)
            }
            let controls =
                repository(of: identity).map { Rule::Rule.Source.Policy.current.controls(negativeFor: $0) } ?? [:]
            for path in controls.keys.sorted() where !paths.isEmpty && !candidates.contains(path) {
                throw .configuration("declared negative control is not a source artifact: \(path)")
            }
            var canonicalFiles: Swift.Set<Swift.String> = []
            var artifacts: [Rule::Rule.Source.Artifact] = []
            for path in candidates.sorted() {
                guard valid(path.description) else { throw .configuration("invalid source artifact path \(path)") }
                let parsed: File.Path
                do throws(File.Path.Error) { parsed = try .init(path.description) } catch {
                    throw .configuration("invalid source artifact path \(path)")
                }
                let file = File(root.path / parsed)
                if upstream, file.stat.isSymlink { continue }
                guard file.stat.isFile, !file.stat.isSymlink else {
                    throw .filesystem("source artifact is missing or not a regular file: \(path)")
                }
                let canonical: File.Path
                do throws(File.System.Canonical.Error) {
                    canonical = try File.System.Canonical.resolve(file.path)
                } catch { throw .filesystem("cannot canonicalize source artifact \(path): \(error)") }
                let rootComponents = Array(rootCanonical.components)
                let fileComponents = Array(canonical.components)
                guard fileComponents.count > rootComponents.count,
                    fileComponents.prefix(rootComponents.count).elementsEqual(rootComponents)
                else { throw .configuration("source artifact escapes workspace member: \(path)") }
                guard canonicalFiles.insert(canonical.description).inserted else {
                    throw .configuration("duplicate canonical source artifact: \(path)")
                }
                artifacts.append(
                    .init(
                        path: path,
                        kind: .swift,
                        purpose: controls[path].map {
                            .control(
                                .init(
                                    identity: $0.identity,
                                    predicate: $0.rule,
                                    expectation: .findings($0.findings)
                                )
                            )
                        } ?? .governedSource,
                        provenance: .authored,
                        digest: try digest(file)
                    )
                )
            }
            return .init(identity: identity, root: rootPath, artifacts: artifacts)
        }

        private static func repository(of identity: Swift.String) -> Rule::Rule.Repository.Slug? {
            Rule::Rule.Repository.Slug(identity.prefix { $0 != "@" })
        }

        private static func bytes(
            of path: Swift.String,
            under root: File.Directory
        ) throws(Rule::Rule.Error) -> [Byte] {
            let parsed: File.Path
            do throws(File.Path.Error) { parsed = try .init(path) } catch {
                throw .configuration("invalid source artifact path \(path)")
            }
            let file = File(root.path / parsed)
            do throws(Either<File.System.Read.Full.Error, Never>) {
                return try file.read.full { span in
                    var result: [Byte] = []
                    result.reserveCapacity(span.count)
                    for index in span.indices { result.append(span[index]) }
                    return result
                }
            } catch { throw .filesystem("cannot read source artifact \(file): \(error)") }
        }

        private static func digest(_ file: File) throws(Rule::Rule.Error) -> Rule::Rule.Source.Artifact.Digest {
            let bytes: [Byte]
            do throws(Either<File.System.Read.Full.Error, Never>) {
                bytes = try file.read.full { span in
                    var result: [Byte] = []
                    result.reserveCapacity(span.count)
                    for index in span.indices { result.append(span[index]) }
                    return result
                }
            } catch { throw .filesystem("cannot read source artifact \(file): \(error)") }
            return .init(NIST.FIPS.`180-4`.SHA256.digest(bytes).hex)
        }

        private static func valid(_ path: Swift.String) -> Swift.Bool {
            guard !path.isEmpty, !path.hasPrefix("/") else { return false }
            let components = path.split(separator: "/", omittingEmptySubsequences: false)
            return !components.contains { $0.isEmpty || $0 == "." || $0 == ".." }
        }
    }
#endif
