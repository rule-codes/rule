#if Command
    package import Command
    import Console
    import Process
    package import Rule

    extension Rule.Application.Sweep {
        package struct Keep: Sendable, Command::Command.`Protocol` {
            package var directory: Swift.String
            package var branch: Swift.String
            package var message: Swift.String
            package var body: Swift.String
            package var name: Swift.String
            package var email: Swift.String

            package init(
                directory: Swift.String = "work/sweeps",
                branch: Swift.String = "sweeps",
                message: Swift.String = "",
                body: Swift.String = "",
                name: Swift.String = "Coen ten Thije Boonkkamp",
                email: Swift.String = "coen@coenttb.com"
            ) {
                self.directory = directory
                self.branch = branch
                self.message = message
                self.body = body
                self.name = name
                self.email = email
            }
        }
    }

    extension Rule.Application.Sweep.Keep {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "keep",
                abstract: "Commit every change in a checkout of the branch that keeps the records, and push it.",
                discussion: """
                    It adds every change in --directory, commits it as --name and --email with --message and --body, and \
                    pushes it to --branch of origin. A push that another push beat rebases on the branch and tries again, \
                    up to 5 times. The exit status is 0 when the commit is pushed or there is nothing to commit, and 1 \
                    when it could not be committed or pushed.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.directory,
                    name: .long(.literal("directory")),
                    placeholder: "directory",
                    help: .init(abstract: "The checkout of the branch (default: work/sweeps).")
                )
                Command::Command.Option(\.branch, name: .long(.literal("branch")), placeholder: "branch", help: .init(abstract: "The branch to push to (default: sweeps)."))
                Command::Command.Option(\.message, name: .long(.literal("message")), placeholder: "text", help: .init(abstract: "The commit's subject."))
                Command::Command.Option(\.body, name: .long(.literal("body")), placeholder: "text", help: .init(abstract: "The commit's body (default: none)."))
                Command::Command.Option(\.name, name: .long(.literal("name")), placeholder: "name", help: .init(abstract: "The commit's author (default: Coen ten Thije Boonkkamp)."))
                Command::Command.Option(\.email, name: .long(.literal("email")), placeholder: "address", help: .init(abstract: "The commit author's email address (default: coen@coenttb.com)."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            guard !message.isEmpty else {
                Console.Output.error("rule codes sweep keep: --message is needed\n")
                Process.Exit.normal(2)
            }
            Process.Exit.normal(await keep())
        }

        package func commit() -> [Swift.String] {
            var arguments = ["-c", "user.name=\(name)", "-c", "user.email=\(email)", "commit", "-q", "-m", message]
            if !body.isEmpty { arguments += ["-m", body] }
            return arguments
        }

        private func keep() async -> Swift.Int32 {
            guard await git(["add", "-A"]).code == 0 else {
                print("The changes in \(directory) could not be added.")
                return 1
            }
            if await git(["diff", "--cached", "--quiet"]).code == 0 {
                print("Nothing to keep in \(directory).")
                return 0
            }
            guard await git(commit()).code == 0 else {
                print("The changes in \(directory) could not be committed.")
                return 1
            }
            for attempt in 1...5 {
                if await git(["push", "-q", "origin", "HEAD:\(branch)"]).code == 0 {
                    print("Kept on \(branch): \(message)")
                    return 0
                }
                _ = await git(["-c", "user.name=\(name)", "-c", "user.email=\(email)", "pull", "-q", "--rebase", "origin", branch])
                do { try await Swift.ContinuousClock().sleep(for: .seconds(attempt * 3)) } catch {}
            }
            print("The commit could not be pushed to \(branch) after 5 tries.")
            return 1
        }

        private func git(_ arguments: [Swift.String]) async -> (code: Swift.Int32, out: Swift.String) {
            do throws(Rule::Rule.Error) {
                return try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                    let output: Process.Output
                    do throws(Process.Error) {
                        output = try Process.Spawn.run(
                            .init(executable: "/usr/bin/env", arguments: ["git", "-C", directory] + arguments, stdout: .pipe, stderr: .inherit)
                        )
                    } catch {
                        throw .process("cannot run git: \(error)")
                    }
                    let code: Swift.Int32 = if case .exited(let value) = output.status { Swift.Int32(value) } else { -1 }
                    return (code, Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self))
                }
            } catch {
                return (-1, "")
            }
        }
    }
#endif
