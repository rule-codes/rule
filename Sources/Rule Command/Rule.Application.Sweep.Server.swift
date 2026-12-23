#if Command
    package import Command
    import Console
    import File_System
    import Process
    package import Rule
    import Rule_Composition

    extension Rule.Application.Sweep {
        // UNFROZEN: the command will gain options.
        package struct Server: Sendable, Command::Command.`Protocol` {
            package var repository: Swift.String
            package var product: Swift.String
            package var sdk: Swift.String
            package var bundle: Swift.String
            package var checksum: Swift.String
            package var triple: Swift.String
            package var at: Swift.String
            package var keep: Swift.String
            package var work: Swift.String

            package init(
                repository: Swift.String = "",
                product: Swift.String = "",
                sdk: Swift.String = "",
                bundle: Swift.String = "",
                checksum: Swift.String = "",
                triple: Swift.String = "",
                at: Swift.String = "",
                keep: Swift.String = "keep",
                work: Swift.String = "work"
            ) {
                self.repository = repository
                self.product = product
                self.sdk = sdk
                self.bundle = bundle
                self.checksum = checksum
                self.triple = triple
                self.at = at
                self.keep = keep
                self.work = work
            }
        }
    }

    extension Rule.Application.Sweep.Server {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "server",
                abstract: "Build a server for static Linux at the newest head of every package it uses, and name the packages that fail.",
                discussion: """
                    The head of --repository is cloned into <work>/server and built without its pins in release with the \
                    Swift SDK --sdk, which is installed from --bundle with --checksum when <keep>/sdks does not hold it. \
                    SwiftPM's clones are kept in <keep>/swiftpm. --at builds named packages at named commits. git reads \
                    the private repositories with rule codes sweep credential, so its variables hold the tokens; git's \
                    global configuration is changed to that, so run it in a container. <work>/summary.md says whether the \
                    build is green, else which packages an error names, and the head of each package; <work>/logs has the \
                    logs. The exit status is 0 on a green build, 1 on a red one, 2 when it could not start.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.repository, name: .long(.literal("repository")), placeholder: "owner/name", help: .init(abstract: "The repository of the server."))
                Command::Command.Option(\.product, name: .long(.literal("product")), placeholder: "name", help: .init(abstract: "The product to build."))
                Command::Command.Option(\.sdk, name: .long(.literal("sdk")), placeholder: "name", help: .init(abstract: "The name of the static Linux SDK, which matches the compiler's version."))
                Command::Command.Option(\.bundle, name: .long(.literal("bundle")), placeholder: "address", help: .init(abstract: "The address of the SDK's bundle."))
                Command::Command.Option(\.checksum, name: .long(.literal("checksum")), placeholder: "checksum", help: .init(abstract: "The checksum of the bundle."))
                Command::Command.Option(\.triple, name: .long(.literal("triple")), placeholder: "triple", help: .init(abstract: "The triple to build for."))
                Command::Command.Option(\.at, name: .long(.literal("at")), placeholder: "package@commit ...", help: .init(abstract: "Commits in place of the newest heads, separated by spaces."))
                Command::Command.Option(\.keep, name: .long(.literal("keep")), placeholder: "directory", help: .init(abstract: "The folder kept between runs (default: keep)."))
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The folder of the build, its logs and its summary (default: work)."))
            }
        }

        package static func failed(_ errors: [Swift.String], product: Swift.String) -> [Swift.String] {
            let names = errors.map { error in
                for folder in [".build/checkouts/", "Packages/"] where error.hasPrefix(folder) {
                    return Swift.String(error.dropFirst(folder.count).prefix { $0 != "/" })
                }
                return product
            }
            return Swift.Set(names).sorted()
        }

        package func summary(isGreen: Swift.Bool, server: Swift.String, errors: [Swift.String], heads: [(name: Swift.String, head: Swift.String)]) -> Swift.String {
            var lines = ["## The server for static Linux (\(triple), \(sdk))", "", "Server at \(server).", ""]
            if isGreen {
                lines.append("Green.")
            } else {
                let failed = Self.failed(errors, product: product)
                lines.append("Red. Packages that fail:")
                lines += failed.isEmpty ? ["- none named in an error; see the log"] : failed.map { "- \($0)" }
                lines += ["", "```"] + errors.prefix(40) + ["```"]
            }
            lines += ["", "<details><summary>Heads built</summary>", "", "| Package | Revision |", "|---|---|"]
            lines += heads.map { "| \($0.name) | \($0.head) |" } + ["</details>"]
            return lines.joined(separator: "\n") + "\n"
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                guard ![repository, product, sdk, bundle, checksum, triple].contains("") else {
                    throw .configuration("--repository, --product, --sdk, --bundle, --checksum and --triple are needed")
                }
                Process.Exit.normal(try await build() ? 0 : 1)
            } catch {
                Console.Output.error("rule codes sweep server: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        private func build() async throws(Rule::Rule.Error) -> Swift.Bool {
            let work = try Rule.Application.Sweep.Part.absolute(self.work)
            let keep = try Rule.Application.Sweep.Part.absolute(self.keep)
            for folder in ["\(work)/logs", "\(keep)/sdks", "\(keep)/swiftpm"] { try Rule.Application.Compose.make(folder) }
            let server = "\(work)/server"
            Rule.Application.Sweep.remove(server)
            var log = Rule.Application.Sweep.Macos.Log(work: work)
            let rule = try Rule.Application.Conformances.absolute("/proc/self/exe")
            try await Self.need(["git", "config", "--global", "credential.helper", "!'\(rule)' codes sweep credential"], &log)
            try await Self.need(["git", "config", "--global", "credential.useHttpPath", "true"], &log)
            try await Self.need(["git", "clone", "--depth", "1", "https://github.com/\(repository)", server], &log)
            try await Self.need(["swift", "--version"], &log)
            if !File(try Rule.Application.Compose.path("\(keep)/sdks/\(sdk).artifactbundle")).stat.isDirectory {
                try await Self.need(["swift", "sdk", "install", bundle, "--checksum", checksum, "--swift-sdks-path", "\(keep)/sdks"], &log)
            }
            Rule.Application.Sweep.remove("\(server)/Package.resolved")
            try await Self.need(["swift", "package", "resolve", "--cache-path", "\(keep)/swiftpm"], in: server, &log)
            for pin in at.split(separator: " ") {
                let parts = pin.split(separator: "@", maxSplits: 1).map(Swift.String.init)
                guard parts.count == 2 else { throw .configuration("--at \(pin) is not package@commit") }
                try await Self.need(["swift", "package", "edit", parts[0], "--revision", parts[1]], in: server, &log)
            }
            var heads: [(name: Swift.String, head: Swift.String)] = []
            for folder in ["\(server)/.build/checkouts", "\(server)/Packages"] {
                guard File(try Rule.Application.Compose.path(folder)).stat.isDirectory else { continue }
                for name in try Rule.Application.Sweep.Graph.entries(of: folder).sorted() {
                    heads.append((name, try await Self.head(of: "\(folder)/\(name)")))
                }
            }
            let flags = ["-c", "release", "--swift-sdk", triple, "--swift-sdks-path", "\(keep)/sdks", "--cache-path", "\(keep)/swiftpm"]
            let before = log.text.count
            let code = try await log.run(["swift", "build"] + flags + ["--product", product], in: server)
            let text = Rule::Rule.Composition.Log.plain(Swift.String(log.text.dropFirst(before)))
            print(text)
            let errors = code == 0 ? [] : Rule.Application.Sweep.Macos.errors(of: text, under: server)
            let summary = summary(isGreen: code == 0, server: try await Self.head(of: server), errors: errors, heads: heads)
            try Rule.Application.Compose.write(summary, at: "\(work)/summary.md")
            for name in Self.failed(errors, product: product) { print("::error title=static Linux::\(name) does not build for \(triple)") }
            return code == 0
        }

        private static func head(of folder: Swift.String) async throws(Rule::Rule.Error) -> Swift.String {
            Rule.Application.Sweep.Build.word(try await Rule.Application.Sweep.Lint.run(["git", "-C", folder, "rev-parse", "--short", "HEAD"]).out)
        }

        private static func need(
            _ program: [Swift.String],
            in directory: Swift.String? = nil,
            _ log: inout Rule.Application.Sweep.Macos.Log
        ) async throws(Rule::Rule.Error) {
            let before = log.text.count
            let code = try await log.run(program, in: directory)
            let text = Swift.String(log.text.dropFirst(before).suffix(4000))
            print(text)
            guard code == 0 else { throw .process("\(program.prefix(3).joined(separator: " ")) ended with \(code)") }
        }
    }
#endif
