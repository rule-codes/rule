#if Command
    package import Command
    import Console
    import Environment
    import File_System
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition

    extension Rule.Application.Sweep {
        package struct Database: Sendable, Command::Command.`Protocol` {
            package var image: Swift.String
            package var tls: Swift.String

            package init(image: Swift.String = "", tls: Swift.String = "") {
                self.image = image
                self.tls = tls
            }
        }
    }

    extension Rule.Application.Sweep.Database {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "database",
                abstract: "Start a PostgreSQL server in Docker on the runner's network, and wait until it answers.",
                discussion: """
                    The server is the container `database`. Its user, password and database are POSTGRES_USER, \
                    POSTGRES_PASSWORD and POSTGRES_DB; without a password it trusts every connection. With --tls, the \
                    server takes TLS: a key and a certificate for localhost, valid for one day, are made in that folder, \
                    and POSTGRES_TLS_CA, the certificate's file, goes to GITHUB_ENV for the steps after this one. The exit \
                    status is 0 when the server answers, and 1 with the server's log when it does not within a minute, or 2 when it could not be started.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.image, name: .long(.literal("image")), placeholder: "image", help: .init(abstract: "The Docker image of the server."))
                Command::Command.Option(
                    \.tls,
                    name: .long(.literal("tls")),
                    placeholder: "folder",
                    help: .init(abstract: "Take TLS, with a key and a certificate made in this folder (default: no TLS).")
                )
            }
        }

        package static func docker(image: Swift.String, tls: Swift.String, hasPassword: Swift.Bool) -> [Swift.String] {
            ["docker", "run", "-d", "--name", "database", "--network", "host", "-e", "POSTGRES_USER", "-e", "POSTGRES_DB", "-e"]
                + [hasPassword ? "POSTGRES_PASSWORD" : "POSTGRES_HOST_AUTH_METHOD=trust"]
                + (tls.isEmpty ? [] : ["-v", "\(tls):/tls:ro"]) + [image]
                + (tls.isEmpty ? [] : ["-c", "ssl=on", "-c", "ssl_cert_file=/tls/server.crt", "-c", "ssl_key_file=/tls/server.key"])
        }

        package static func certificate(in folder: Swift.String) -> [[Swift.String]] {
            [
                ["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1", "-subj", "/CN=localhost"]
                    + ["-addext", "subjectAltName=DNS:localhost,IP:127.0.0.1", "-keyout", "\(folder)/server.key", "-out", "\(folder)/server.crt"],
                ["sudo", "chown", "999:999", "\(folder)/server.key", "\(folder)/server.crt"],
                ["sudo", "chmod", "600", "\(folder)/server.key"],
            ]
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                guard !image.isEmpty, let user = Environment.read("POSTGRES_USER"), let name = Environment.read("POSTGRES_DB") else {
                    throw .configuration("--image, POSTGRES_USER and POSTGRES_DB are needed")
                }
                var folder = ""
                if !tls.isEmpty {
                    try Rule.Application.Compose.make(tls)
                    folder = try Rule.Application.Conformances.absolute(tls)
                    for command in Self.certificate(in: folder) { try await Self.need(command) }
                    try Self.export("POSTGRES_TLS_CA=\(folder)/server.crt")
                }
                try await Self.need(Self.docker(image: image, tls: folder, hasPassword: Environment.read("POSTGRES_PASSWORD")?.isEmpty == false))
                for _ in 0..<60 {
                    let asked = try await Rule.Application.Sweep.Lint.run(["docker", "exec", "database", "pg_isready", "-h", "localhost", "-U", user, "-d", name])
                    if asked.code == 0 {
                        print("The database answers")
                        return
                    }
                    do { try await Swift.ContinuousClock().sleep(for: .seconds(1)) } catch {}
                }
            } catch {
                Console.Output.error("rule codes sweep database: \(error)\n")
                Process.Exit.normal(2)
            }
            _ = try await Rule.Application.Sweep.Build.spawn(["docker", "logs", "database"])
            Console.Output.error("rule codes sweep database: the server did not answer within a minute\n")
            Process.Exit.normal(1)
        }

        private static func need(_ command: [Swift.String]) async throws(Rule::Rule.Error) {
            let code = try await Rule.Application.Sweep.Build.spawn(command)
            guard code == 0 else { throw .process("\(command.prefix(3).joined(separator: " ")) ended with \(code)") }
        }

        private static func export(_ line: Swift.String) throws(Rule::Rule.Error) {
            guard let file = Environment.read("GITHUB_ENV"), !file.isEmpty else {
                print(line)
                return
            }
            let path = try Rule.Application.Compose.path(file)
            let before = File.System.Stat.exists(at: path) ? try Rule::Rule.Composition.text(at: path) : ""
            try Rule.Application.Compose.write(before + line + "\n", at: file)
        }
    }
#endif
