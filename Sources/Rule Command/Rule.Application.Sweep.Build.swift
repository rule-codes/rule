#if Command
    package import Command
    import Console
    import Process
    package import Rule

    extension Rule.Application.Sweep {
        package struct Build: Sendable, Command::Command.`Protocol` {
            package var repository: Swift.String
            package var commit: Swift.String
            package var path: Swift.String
            package var product: Swift.String
            package var configuration: Swift.String
            package var into: Swift.String
            package var image: Swift.String
            package var xcode: Swift.String
            package var source: Swift.String

            package init(
                repository: Swift.String = "rule-codes/rule",
                commit: Swift.String = "",
                path: Swift.String = "",
                product: Swift.String = "rule",
                configuration: Swift.String = "release",
                into: Swift.String = "out/rule",
                image: Swift.String = "",
                xcode: Swift.String = "",
                source: Swift.String = "work-build"
            ) {
                self.repository = repository
                self.commit = commit
                self.path = path
                self.product = product
                self.configuration = configuration
                self.into = into
                self.image = image
                self.xcode = xcode
                self.source = source
            }
        }
    }

    extension Rule.Application.Sweep.Build {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "build",
                abstract: "Build one product of a repository at one commit, as a file that runs on the runner.",
                discussion: """
                    It fetches --repository (owner/name, on GitHub) at --commit into --source, builds --product of the \
                    package at --path in that checkout, with --configuration and every trait on, and copies the executable to --into. On \
                    Linux the Swift standard library is linked in, so the file runs on a runner without a toolchain; \
                    with --image the build runs in that Docker image (with libsqlite3-dev), and the file belongs to \
                    the user that runs the command. On macOS, --xcode names the Xcode version to build with. The \
                    checkout is removed after the build. The exit status is 0 when the file is written, 1 when the build \
                    failed, 2 when the commit could not be fetched.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.repository,
                    name: .long(.literal("repository")),
                    placeholder: "owner/name",
                    help: .init(abstract: "The repository (default: rule-codes/rule).")
                )
                Command::Command.Option(\.commit, name: .long(.literal("commit")), placeholder: "sha", help: .init(abstract: "The commit to build."))
                Command::Command.Option(\.path, name: .long(.literal("path")), placeholder: "folder", help: .init(abstract: "The package's folder in the repository (default: its root)."))
                Command::Command.Option(\.product, name: .long(.literal("product")), placeholder: "name", help: .init(abstract: "The executable product (default: rule)."))
                Command::Command.Option(
                    \.configuration,
                    name: .long(.literal("configuration")),
                    placeholder: "name",
                    help: .init(abstract: "debug or release (default: release).")
                )
                Command::Command.Option(\.into, name: .long(.literal("into")), placeholder: "file", help: .init(abstract: "Where the executable goes (default: out/rule)."))
                Command::Command.Option(\.image, name: .long(.literal("image")), placeholder: "image", help: .init(abstract: "On Linux, the Docker image to build in (default: none)."))
                Command::Command.Option(\.xcode, name: .long(.literal("xcode")), placeholder: "version", help: .init(abstract: "On macOS, the Xcode version (default: the selected one)."))
                Command::Command.Option(
                    \.source,
                    name: .long(.literal("source")),
                    placeholder: "directory",
                    help: .init(abstract: "Where the commit is checked out (default: work-build).")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let parts = repository.split(separator: "/").map(Swift.String.init)
            guard parts.count == 2, !commit.isEmpty, configuration == "debug" || configuration == "release" else {
                Console.Output.error("rule codes sweep build: --repository owner/name, --commit and --configuration debug or release are needed\n")
                Process.Exit.normal(2)
            }
            let checkout: Swift.String
            do throws(Rule::Rule.Error) {
                let root = try Rule.Application.Sweep.Part.absolute(source)
                try await Rule.Application.Sweep.fetch(parts[1], at: .init(sha: commit, owner: parts[0]), into: root)
                checkout = "\(root)/\(parts[1])"
            } catch {
                Console.Output.error("rule codes sweep build: \(repository) at \(commit) could not be fetched: \(error)\n")
                Process.Exit.normal(2)
            }
            let code = await build(checkout: checkout)
            Rule.Application.Sweep.remove(source)
            if code == 0 {
                print("\(product) of \(repository) at \(commit) is at \(into)")
            } else {
                print("::error::\(product) of \(repository) at \(commit) did not build")
            }
            Process.Exit.normal(code == 0 ? 0 : 1)
        }

        private func build(checkout: Swift.String) async -> Swift.Int32 {
            do throws(Rule::Rule.Error) {
                let (folder, file) = try Self.destination(into)
                let package = path.isEmpty ? checkout : "\(checkout)/\(path)"
                let program: [Swift.String]
                #if os(Linux)
                    if image.isEmpty {
                        program = ["bash", "-ec", script(package: package, scratch: "\(package)/.build", into: file, owner: nil)]
                    } else {
                        let owner = try await Self.owner()
                        let setup = "apt-get update -qq && apt-get install -y -qq libsqlite3-dev > /dev/null\n"
                        program =
                            ["docker", "run", "--rm", "-v", "\(checkout):\(checkout)", "-v", "\(folder):\(folder)", image]
                            + ["bash", "-ec", setup + script(package: package, scratch: "/tmp/build", into: file, owner: owner)]
                    }
                #else
                    let developer = xcode.isEmpty ? [] : ["DEVELOPER_DIR=/Applications/Xcode_\(xcode).app/Contents/Developer"]
                    program = developer + ["bash", "-ec", script(package: package, scratch: "\(package)/.build", into: file, owner: nil)]
                #endif
                return try await Self.spawn(program)
            } catch {
                Console.Output.error("rule codes sweep build: \(error)\n")
                return 1
            }
        }

        static func destination(_ into: Swift.String) throws(Rule::Rule.Error) -> (folder: Swift.String, file: Swift.String) {
            let slash = into.lastIndex(of: "/")
            let parent = slash.map { Swift.String(into[..<$0]) } ?? "."
            let name = slash.map { Swift.String(into[into.index(after: $0)...]) } ?? into
            let folder = try Rule.Application.Sweep.Part.absolute(parent.isEmpty ? "/" : parent)
            return (folder, folder.hasSuffix("/") ? folder + name : "\(folder)/\(name)")
        }

        package func script(package: Swift.String, scratch: Swift.String, into: Swift.String, owner: Swift.String?) -> Swift.String {
            var flags = "--package-path '\(package)' --scratch-path '\(scratch)' -c \(configuration) --enable-all-traits"
            #if os(Linux)
                flags += " --static-swift-stdlib"
            #endif
            var lines = [
                "swift --version",
                "swift build \(flags) --product '\(product)'",
                "cp \"$(swift build \(flags) --show-bin-path)/\(product)\" '\(into)'",
            ]
            if let owner { lines.append("chown -R \(owner) '\(into)' '\(package)'") }
            return lines.joined(separator: "\n")
        }

        static func owner() async throws(Rule::Rule.Error) -> Swift.String {
            let user = try await Rule.Application.Sweep.Lint.run(["id", "-u"])
            let group = try await Rule.Application.Sweep.Lint.run(["id", "-g"])
            return "\(Self.word(user.out)):\(Self.word(group.out))"
        }

        static func word(_ text: Swift.String) -> Swift.String {
            text.split(whereSeparator: \.isWhitespace).first.map(Swift.String.init) ?? ""
        }

        static func spawn(_ program: [Swift.String]) async throws(Rule::Rule.Error) -> Swift.Int32 {
            try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                let output: Process.Output
                do throws(Process.Error) {
                    output = try Process.Spawn.run(.init(executable: "/usr/bin/env", arguments: program, stdout: .inherit, stderr: .inherit))
                } catch {
                    throw .process("cannot run \(program.prefix(3).joined(separator: " ")): \(error)")
                }
                return if case .exited(let value) = output.status { Swift.Int32(value) } else { -1 }
            }
        }
    }
#endif
