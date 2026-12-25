#if Command
    package import File_System
    import Git
    import NIST_FIPS_180_4
    package import Rule
    import Rule_Source_Policy
    internal import Rule_Source_Profile
    package import Source_Profile
    import Source_Repair
    import Thread

    extension Rule.Source.Application {
        package enum Executable: Sendable, Equatable {
            case published
            case local(executable: Swift.String)
        }

        package func prepare(
            subject: Rule::Rule.Source.Subject,
            xcodeApplication: Swift.String? = nil,
            tools: File.Directory? = nil,
            swiftLint swiftLintSelection: Executable = .published,
            linter linterSelection: Executable
        ) async throws(Rule.Error) -> Rule.Source.Preparation {
            try await prepare(
                directory: try Self.directory(artifactsIn: subject.root),
                tools: tools,
                binding: .package(subject.binding),
                repository: subject.repository.flatMap { Rule.Repository.Coordinate($0) },
                xcodeApplication: xcodeApplication,
                swiftLint: swiftLintSelection,
                linter: linterSelection
            )
        }

        private func prepare(
            directory: File.Directory,
            tools shared: File.Directory?,
            binding: Rule.Source.Preparation.Binding,
            repository: Rule.Repository.Coordinate?,
            xcodeApplication: Swift.String?,
            swiftLint swiftLintSelection: Executable,
            linter linterSelection: Executable
        ) async throws(Rule.Error) -> Rule.Source.Preparation {
            let policy = Rule.Source.Policy.current
            do throws(Either<Thread::Thread.Pool.Error, File.System.Create.Directory.Error>) {
                try await directory.create.recursive(on: .shared)
            } catch {
                throw .filesystem("cannot create source profile directory \(directory): \(error)")
            }

            let tools = shared ?? directory[directory: File.Path.Component(unchecked: "tools")]
            Rule.Source.Digests.shared.keep(in: tools)
            let acquisition = Rule.Source.Acquisition(process: process)
            let swiftFormatAsset = try Self.engine("swift-format", policy: policy).executable
            let swiftFormatXcode = try await acquisition.application(for: swiftFormatAsset, given: xcodeApplication, under: tools)
            let swiftFormat = try await acquisition.acquire(
                swiftFormatAsset,
                executable: true,
                xcodeApplication: swiftFormatXcode,
                into: tools
            )
            let swiftFormatXcodeBuild = try await acquisition.observedXcodeBuild(
                of: swiftFormatAsset,
                xcodeApplication: swiftFormatXcode,
                under: tools
            )
            let swiftLintToolFile: File
            let swiftLint: Rule.Source.Preparation.Tool
            switch swiftLintSelection {
            case .published:
                let asset = try Self.engine("swiftlint", policy: policy).executable
                swiftLintToolFile = try await acquisition.acquire(asset, executable: true, into: tools)
                swiftLint = .init(origin: .published(asset: asset.name), digest: asset.digest)

            case .local(let executable):
                guard let path = File.Path(checking: executable) else {
                    throw .configuration("invalid local source tool path")
                }
                let snapshot = try acquisition.snapshot(
                    executable: path,
                    name: "swiftlint",
                    into: tools
                )
                swiftLintToolFile = snapshot.file
                swiftLint = .init(origin: .local, digest: snapshot.digest)
            }
            let linterToolFile: File
            let linter: Rule.Source.Preparation.Tool
            switch linterSelection {
            case .published:
                throw .configuration("the source policy pins no linter runner; the rule executable is the runner")

            case .local(let executable):
                guard let path = File.Path(checking: executable) else {
                    throw .configuration("invalid local source tool path")
                }
                let snapshot = try acquisition.snapshot(
                    executable: path,
                    name: Executable.runner,
                    into: tools
                )
                linterToolFile = snapshot.file
                linter = .init(origin: .local, digest: snapshot.digest)
            }
            let swiftFormatExecutable = swiftFormat.description
            let swiftLintExecutable = swiftLintToolFile.description
            let linterExecutable = linterToolFile.description
            let swiftFormatTool = swiftFormatAsset.digest
            let swiftLintTool = swiftLint.digest
            let linterTool = linter.digest
            let format = directory[file: try Self.component(policy.format.document.path.description)]
            do throws(Either<Thread::Thread.Pool.Error, File.System.Write.Atomic.Error>) {
                try await format.write.atomic(policy.format.document.contents, on: .shared)
            } catch { throw .filesystem("cannot render \(format): \(error)") }
            let formatRepair = directory[file: try Self.component(policy.format.repair.path.description)]
            do throws(Either<Thread::Thread.Pool.Error, File.System.Write.Atomic.Error>) {
                try await formatRepair.write.atomic(policy.format.repair.contents, on: .shared)
            } catch { throw .filesystem("cannot render \(formatRepair): \(error)") }
            let swiftLintConfiguration = directory[file: try Self.component(policy.lint.document.path.description)]
            do throws(Either<Thread::Thread.Pool.Error, File.System.Write.Atomic.Error>) {
                try await swiftLintConfiguration.write.atomic(policy.lint.document.contents, on: .shared)
            } catch { throw .filesystem("cannot render \(swiftLintConfiguration): \(error)") }

            var profiles: [Swift.String: Rule::Rule.Source.Profile.Digest] = [:]
            var verifiedProfiles: [Swift.String] = []
            for bundle in policy.bundles {
                let rules = bundle.rules
                let artifact = policy.linter(bundle: bundle, rules: rules)
                let linter = directory[
                    file: try Self.component("\(bundle.token)-\(artifact.path)")
                ]
                do throws(Either<Thread::Thread.Pool.Error, File.System.Write.Atomic.Error>) {
                    try await linter.write.atomic(artifact.contents, on: .shared)
                } catch { throw .filesystem("cannot render \(linter): \(error)") }
                try await Self.verify(
                    profile: linter.description,
                    bundle: bundle,
                    linterExecutable: linterExecutable,
                    directory: directory,
                    environment: Self.runtime(swiftFormat: swiftFormatExecutable),
                    process: process
                )
                verifiedProfiles.append(bundle.token)
                profiles[bundle.token] =
                    policy.profile(
                        format: (executable: swiftFormatExecutable, tool: swiftFormatTool, configuration: format.path),
                        lint: (executable: swiftLintExecutable, tool: swiftLintTool, configuration: swiftLintConfiguration.path),
                        linter: (executable: linterExecutable, tool: linterTool, configuration: linter.path),
                        bundle: bundle,
                        linterRules: rules,
                        repository: repository,
                        linterEnvironment: linterEnvironment(swiftFormat: swiftFormatExecutable)
                    ).digest
            }
            let preparation = Rule.Source.Preparation(
                policyRevision: policy.revision,
                binding: binding,
                format: .init(executable: swiftFormatExecutable, tool: swiftFormatTool, xcode: swiftFormatXcodeBuild),
                lint: .init(executable: swiftLintExecutable, tool: swiftLint),
                linter: .init(executable: linterExecutable, tool: linter),
                directory: directory,
                profiles: profiles,
                verifiedProfiles: verifiedProfiles.sorted()
            )
            let receipt = directory[file: File.Path.Component(unchecked: "receipt.json")]
            do throws(Either<Thread::Thread.Pool.Error, File.System.Write.Atomic.Error>) {
                try await receipt.write.atomic(Swift.type(of: preparation).serialize(preparation).serialize(keys: true ? .sorted : .preserved) + "\n", on: .shared)
            } catch { throw .filesystem("cannot write source preparation receipt \(receipt): \(error)") }
            return preparation
        }

        static func verify(
            profile: Swift.String,
            bundle: Rule.Source.Bundle,
            linterExecutable: Swift.String,
            directory: File.Directory,
            environment: [Swift.String: Swift.String] = [:],
            process: Rule::Rule.Source.Engine.Process
        ) async throws(Rule.Error) {
            let result = await process.run(
                linterExecutable,
                ["--profile", profile, directory.description],
                directory.description,
                ["SWIFT_LINTER_BUNDLE": bundle.token].merging(environment, uniquingKeysWith: { bundle, _ in bundle })
            )
            guard result.status == 0 else {
                throw .configuration(
                    "rendered source linter profile for \(bundle.token) is not the pinned "
                        + "engine's baked bundle: \(result.diagnostics)\(result.output)"
                )
            }
        }

        private static func engine(
            _ token: Swift.String,
            policy: Rule.Source.Policy
        ) throws(Rule.Error) -> Rule.Source.Policy.Engine {
            guard let platform = Rule.Source.Policy.Platform.host else {
                throw .configuration(
                    "the source policy pins tools for "
                        + Rule.Source.Policy.Platform.allCases.map(\.token).joined(separator: " and ")
                        + " only"
                )
            }
            guard let engine = policy.engine(.init(token), on: platform) else {
                throw .configuration("source policy must declare exactly one \(platform.token) \(token) engine")
            }
            return engine
        }

        static func runtime(
            swiftFormat executable: Swift.String,
            on platform: Rule.Source.Policy.Platform? = .host
        ) -> [Swift.String: Swift.String] {
            guard platform == .linuxX86_64 else { return [:] }
            let components = executable.split(separator: "/", omittingEmptySubsequences: false)
            guard components.count > 2, components.dropLast().last == "bin" else { return [:] }
            return [
                "LD_LIBRARY_PATH": components.dropLast(2).joined(separator: "/") + "/lib/swift/linux"
            ]
        }

        func linterEnvironment(swiftFormat executable: Swift.String) -> [Swift.String: Swift.String] {
            Self.runtime(swiftFormat: executable).merging(standing?.environment ?? [:]) { runtime, _ in runtime }
        }

        package static func directory(
            artifactsIn packageRoot: Swift.String
        ) throws(Rule.Error)
            -> File.Directory
        {
            let path: File.Path
            do throws(File.Path.Error) { path = try .init(packageRoot) } catch {
                throw .configuration("invalid source package path \(packageRoot)")
            }
            let root = File.Directory(path)
            guard root[file: File.Path.Component(unchecked: "Package.swift")].stat.isFile else {
                throw .configuration("source package manifest is missing at \(packageRoot)")
            }
            return root[directory: File.Path.Component(unchecked: ".source")]
        }

        static func digest(
            file path: File.Path
        ) throws(Rule.Error)
            -> Rule::Rule.Source.Profile.Digest
        {
            try Rule.Source.Digests.shared.digest(of: path) { () throws(Rule.Error) in try Self.hash(file: path) }
        }

        static func hash(
            file path: File.Path
        ) throws(Rule.Error)
            -> Rule::Rule.Source.Profile.Digest
        {
            let file = File(path)
            let bytes: [Byte]
            do throws(Either<File.System.Read.Full.Error, Never>) {
                bytes = try File.System.Read.Full.read(from: file.path) { span in
                    var result: [Byte] = []
                    result.reserveCapacity(span.count)
                    for index in span.indices { result.append(span[index]) }
                    return result
                }
            } catch { throw .filesystem("cannot read source tool \(path): \(error)") }
            return .init(NIST.FIPS.`180-4`.SHA256.digest(bytes).hex)
        }

        static func matches(
            file path: File.Path,
            digest expected: Rule::Rule.Source.Profile.Digest
        ) -> Swift.Bool {
            do throws(Rule.Error) { return try Self.digest(file: path) == expected } catch {
                return false
            }
        }

        private static func component(
            _ name: Swift.String
        ) throws(Rule.Error)
            -> File.Path.Component
        {
            do throws(File.Path.Component.Error) { return try .init(name) } catch {
                throw .configuration("invalid source preparation artifact name \(name): \(error)")
            }
        }
    }

    extension Rule.Source.Application.Executable {

        package static let runner = "swift-linter"
    }
#endif
