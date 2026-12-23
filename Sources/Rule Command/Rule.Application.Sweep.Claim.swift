#if Command
    import Byte
    package import Command
    import Console
    import Environment
    import IETF_RFC_4648
    import ISO_8601
    import JSON
    import Process
    package import Rule

    extension Rule.Application.Sweep {
        package struct Claim: Sendable, Command::Command.`Protocol` {
            package var kind: Swift.String
            package var platform: Swift.String
            package var repository: Swift.String
            package var branch: Swift.String
            package var name: Swift.String
            package var email: Swift.String

            package init(
                kind: Swift.String = "",
                platform: Swift.String = "",
                repository: Swift.String = "",
                branch: Swift.String = "sweeps",
                name: Swift.String = "Coen ten Thije Boonkkamp",
                email: Swift.String = "coen@coenttb.com"
            ) {
                self.kind = kind
                self.platform = platform
                self.repository = repository
                self.branch = branch
                self.name = name
                self.email = email
            }
        }
    }

    extension Rule.Application.Sweep.Claim {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "claim",
                abstract: "Claim the start of a platform's whole sweep on one kind of runner, at least an hour after the last.",
                discussion: """
                    It writes the time to starts/<kind>/<platform> on the branch --branch of --repository (default: \
                    GITHUB_REPOSITORY) and pushes it, through gh with GH_TOKEN. GitHub's clock gives the time. The exit \
                    status is 1, and nothing is claimed, when another platform of the same kind claimed a whole sweep \
                    less than an hour ago: that sweep waits for a later census run. A write that another claim beat reads \
                    the branch again, so of two claims at once one goes and one waits. Any other failure exits 0: a claim \
                    that cannot be read or written never stops a sweep.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.kind, name: .long(.literal("kind")), placeholder: "kind", help: .init(abstract: "The kind of runner: linux, macos or windows."))
                Command::Command.Option(\.platform, name: .long(.literal("platform")), placeholder: "platform", help: .init(abstract: "The platform whose whole sweep starts."))
                Command::Command.Option(
                    \.repository,
                    name: .long(.literal("repository")),
                    placeholder: "owner/name",
                    help: .init(abstract: "The repository that holds the branch (default: GITHUB_REPOSITORY).")
                )
                Command::Command.Option(\.branch, name: .long(.literal("branch")), placeholder: "branch", help: .init(abstract: "The branch that holds the claims (default: sweeps)."))
                Command::Command.Option(\.name, name: .long(.literal("name")), placeholder: "name", help: .init(abstract: "The commit's author (default: Coen ten Thije Boonkkamp)."))
                Command::Command.Option(\.email, name: .long(.literal("email")), placeholder: "address", help: .init(abstract: "The commit author's email address (default: coen@coenttb.com)."))
            }
        }

        package static func waits(for platform: Swift.String, kind: Swift.String, starts: [(platform: Swift.String, at: Swift.String)], now: Swift.Int) -> Swift.String? {
            for start in starts where start.platform != platform {
                guard let since = seconds(start.at) else { continue }
                if now - since < 3_600 {
                    return "The whole \(start.platform) sweep started at \(start.at), less than an hour ago, on the same \(kind) runners: this whole sweep waits for a later census run."
                }
            }
            return nil
        }

        package static func seconds(_ text: Swift.String) -> Swift.Int? {
            let trimmed = Swift.String(text.filter { !$0.isWhitespace })
            let value: ISO.`8601`.DateTime
            do throws(ISO.`8601`.DateTime.Parser.Error) {
                value = try ISO.`8601`.DateTime(trimmed)
            } catch {
                return nil
            }
            return value.date.daysSinceUnixEpoch * 86_400 + value.hour * 3_600 + value.minute * 60 + value.second - value.offset.seconds
        }

        package static func text(_ seconds: Swift.Int) -> Swift.String? {
            let second = (seconds % 86_400 + 86_400) % 86_400
            let date: ISO.`8601`.CalendarDate
            do throws(ISO.`8601`.CalendarDate.Error) {
                date = try ISO.`8601`.CalendarDate(daysSinceUnixEpoch: (seconds - second) / 86_400)
            } catch {
                return nil
            }
            let value: ISO.`8601`.DateTime
            do throws(ISO.`8601`.DateTime.Error) {
                value = try ISO.`8601`.DateTime(date: date, hour: second / 3_600, minute: second % 3_600 / 60, second: second % 60)
            } catch {
                return nil
            }
            return ISO.`8601`.DateTime.Formatter.format(value)
        }

        static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]

        package static func date(headers: Swift.String) -> Swift.Int? {
            for line in headers.split(whereSeparator: \.isNewline) {
                guard line.lowercased().hasPrefix("date:") else { continue }
                let words = line.dropFirst(5).split(separator: " ").map(Swift.String.init)
                guard words.count == 6,
                    let day = Swift.Int(words[1]),
                    let month = months.firstIndex(of: words[2].lowercased()),
                    let year = Swift.Int(words[3])
                else { return nil }
                let time = words[4].split(separator: ":").compactMap { Swift.Int($0) }
                guard time.count == 3 else { return nil }
                let digits = { (value: Swift.Int, count: Swift.Int) -> Swift.String in
                    let text = Swift.String(value)
                    return Swift.String(repeating: "0", count: max(0, count - text.count)) + text
                }
                return seconds(
                    "\(digits(year, 4))-\(digits(month + 1, 2))-\(digits(day, 2))T\(digits(time[0], 2)):\(digits(time[1], 2)):\(digits(time[2], 2))Z"
                )
            }
            return nil
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let repository = self.repository.isEmpty ? (Environment.read("GITHUB_REPOSITORY") ?? "") : self.repository
            guard !kind.isEmpty, !platform.isEmpty, !repository.isEmpty else {
                Console.Output.error("rule codes sweep claim: --kind, --platform and a repository are needed\n")
                Process.Exit.normal(2)
            }
            Process.Exit.normal(await claim(in: repository))
        }

        package mutating func claimed() async -> Swift.Bool {
            let repository = self.repository.isEmpty ? (Environment.read("GITHUB_REPOSITORY") ?? "") : self.repository
            return await claim(in: repository) == 0
        }

        private func claim(in repository: Swift.String) async -> Swift.Int32 {
            let directory = "repos/\(repository)/contents/starts/\(kind)"
            for attempt in 1...5 {
                let listing = await Self.gh(["api", "-i", "\(directory)?ref=\(branch)"])
                let parts = Self.split(listing.out)
                guard let now = Self.date(headers: parts.headers), let stamp = Self.text(now) else {
                    print("The branch \(branch) could not be read; the whole sweep goes on without a claim.")
                    return 0
                }
                var entries: [JSON] = []
                if listing.code == 0 {
                    do throws(JSON.Error) {
                        entries = try JSON.parse(parts.body).array ?? []
                    } catch {
                        print("The branch \(branch) could not be read; the whole sweep goes on without a claim.")
                        return 0
                    }
                } else if !parts.headers.contains(" 404") {
                    print("The branch \(branch) could not be read; the whole sweep goes on without a claim.")
                    return 0
                }
                var starts: [(platform: Swift.String, at: Swift.String)] = []
                var own = ""
                for entry in entries where Swift.String(entry["type"]) == "file" {
                    let name = Swift.String(entry["name"])
                    if name == platform {
                        own = Swift.String(entry["sha"])
                        continue
                    }
                    let file = await Self.gh(["api", "-H", "Accept: application/vnd.github.raw", "\(directory)/\(name)?ref=\(branch)"])
                    if file.code == 0 { starts.append((name, file.out)) }
                }
                if let line = Self.waits(for: platform, kind: kind, starts: starts, now: now) {
                    print(line)
                    return 1
                }
                var arguments = [
                    "api", "-X", "PUT", "\(directory)/\(platform)",
                    "-f", "message=The whole \(platform) sweep starts on the \(kind) runners",
                    "-f", "content=\([Byte](utf8: stamp + "\n").base64.encoded())",
                    "-f", "branch=\(branch)",
                    "-f", "committer[name]=\(name)",
                    "-f", "committer[email]=\(email)",
                ]
                if !own.isEmpty { arguments += ["-f", "sha=\(own)"] }
                if await Self.gh(arguments).code == 0 {
                    print("Claimed the whole \(platform) sweep's start on the \(kind) runners at \(stamp).")
                    return 0
                }
                do { try await Swift.ContinuousClock().sleep(for: .seconds(attempt * 2)) } catch {}
            }
            print("The claim could not be written; the whole sweep goes on without one.")
            return 0
        }

        static func split(_ text: Swift.String) -> (headers: Swift.String, body: Swift.String) {
            let normal = text.replacing("\r\n", with: "\n")
            guard let blank = normal.firstRange(of: "\n\n") else { return (normal, "") }
            return (Swift.String(normal[normal.startIndex..<blank.lowerBound]), Swift.String(normal[blank.upperBound...]))
        }

        static func gh(_ arguments: [Swift.String]) async -> (code: Swift.Int32, out: Swift.String) {
            do throws(Rule::Rule.Error) {
                return try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                    let output: Process.Output
                    do throws(Process.Error) {
                        output = try Process.Spawn.run(
                            .init(executable: "/usr/bin/env", arguments: ["gh"] + arguments, stdout: .pipe, stderr: .pipe)
                        )
                    } catch {
                        throw .process("cannot run gh: \(error)")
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
